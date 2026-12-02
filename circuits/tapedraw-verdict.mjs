// TapeDraw verdict circuit — TAPEDRAW_VERDICT_V1.
//
// 16 inputs = the two entropy bytes the TapeDraw contract derives on-chain
// (byte0 = bits 0..7, byte1 = bits 8..15, LSB-first packing). 8 outputs = one
// verdict byte; the contract computes winningIndex = verdict % entrants.
//
// Reference spec (plain arithmetic, this is the ground truth):
//   s   = (a + b) & 0xff
//   d   = a ^ b
//   p   = (s * 61) & 0xff
//   q   = (d * 23) & 0xff
//   m   = p ^ q ^ rotl8(s, 3) ^ rotl8(d, 5)
//   out = ((m * 191) & 0xff) ^ rotl8(m, 5) ^ a
// The second multiply round flattens the output distribution: over all
// 65,536 inputs every output byte occurs 238–276 times (uniform = 256,
// chi^2 = 68 on 255 dof) — stage 1 alone was skewed 92–504.
//
// The netlist is built with the optimising NAND builder from Stego's
// open-source circuit libs (MIT, github.com/kvzuobai/stego — circuits/lib),
// then proven bit-for-bit against the spec on ALL 65,536 inputs before
// anything is taped out.
import fs from "fs";
import { ethers } from "ethers";
import { Logic } from "./lib/logic.mjs";
import { decode, simulate, toHex } from "./lib/netlist.mjs";

export function reference(a, b) {
  const s = (a + b) & 0xff;
  const d = a ^ b;
  const p = (s * 61) & 0xff;
  const q = (d * 23) & 0xff;
  const rotl = (x, k) => ((x << k) | (x >> (8 - k))) & 0xff;
  const m = (p ^ q ^ rotl(s, 3) ^ rotl(d, 5)) & 0xff;
  return (((m * 191) & 0xff) ^ rotl(m, 5) ^ a) & 0xff;
}

const xorWord = (L, x, y) => x.map((xi, i) => L.xor(xi, y[i]));
const shiftWord = (x, sh) => x.map((_, i) => (i < sh ? 0 : x[i - sh])); // (x << sh) truncated to 8 bits, LSB-first array
const rotlWord = (x, k) => x.map((_, i) => x[(i - k + 8) % 8]);

function constMul(L, x, k) {
  // x * k (mod 256) as a sum of shifted copies of x; shifts are free wiring.
  let acc = null;
  for (let bit = 0; bit < 8; bit++) {
    if ((k >> bit) & 1) {
      const term = shiftWord(x, bit);
      acc = acc === null ? term : L.add(acc, term).slice(0, 8);
    }
  }
  return acc;
}

export function build() {
  const L = new Logic(16);
  const A = L.word(0, 8);   // byte0 bits, LSB first
  const B = L.word(8, 8);   // byte1 bits, LSB first
  const S = L.add(A, B).slice(0, 8);
  const D = xorWord(L, A, B);
  const P = constMul(L, S, 61);
  const Q = constMul(L, D, 23);
  const R1 = rotlWord(S, 3);
  const R2 = rotlWord(D, 5);
  const M = P.map((p, i) => L.xor(L.xor(p, Q[i]), L.xor(R1[i], R2[i])));
  const T = constMul(L, M, 191);
  const R3 = rotlWord(M, 5);
  const OUT = T.map((t, i) => L.xor(L.xor(t, R3[i]), A[i]));
  return L.compile(OUT); // { netlist, nIn, nOut, gateCount, outSignals }
}

// ---------------------------------------------------------------------------
if (import.meta.url === `file://${process.argv[1]}`) {
  const c = build();
  console.log(`built: nIn=${c.nIn} nOut=${c.nOut} gates=${c.gateCount} netlistBytes=${c.netlist.length}`);

  // Exhaustive off-chain proof: decoded netlist simulation vs reference spec.
  const els = decode(c.netlist, c.nIn);
  const inp = new Uint8Array(2);
  const hist = new Array(256).fill(0);
  let bad = 0;
  for (let a = 0; a < 256; a++) {
    for (let b = 0; b < 256; b++) {
      inp[0] = a; inp[1] = b;
      const got = simulate(els, c.nIn, c.nOut, inp)[0];
      const want = reference(a, b);
      hist[got]++;
      if (got !== want) { if (bad++ < 5) console.log(`  MISMATCH a=${a} b=${b} got=${got} want=${want}`); }
    }
  }
  const min = Math.min(...hist), max = Math.max(...hist);
  console.log(`exhaustive: 65536 cases, mismatches=${bad}; output histogram min=${min} max=${max} (uniform = 256)`);

  const summary = {
    name: "TAPEDRAW_VERDICT_V1",
    spec: "s=(a+b)&255; d=a^b; p=(s*61)&255; q=(d*23)&255; m=p^q^rotl8(s,3)^rotl8(d,5); out=((m*191)&255)^rotl8(m,5)^a",
    nIn: c.nIn, nOut: c.nOut, gateCount: c.gateCount, transistorsToBurn: c.gateCount,
    netlistBytes: c.netlist.length,
    netlistHash: ethers.keccak256(toHex(c.netlist)),
    exhaustive: { cases: 65536, mismatches: bad, histogramMin: min, histogramMax: max },
    netlist: toHex(c.netlist),
  };
  fs.writeFileSync(new URL("./out/TAPEDRAW_VERDICT_V1.json", import.meta.url), JSON.stringify(summary, null, 1));
  console.log("wrote out/TAPEDRAW_VERDICT_V1.json, netlistHash:", summary.netlistHash);
  process.exit(bad ? 1 : 0);
}

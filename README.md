# TapeDraw

**A verifiable raffle for the X Layer ecosystem — the winner is decided by a TapeOut circuit, not by a server.**

Entry for the **X Layer TapeOut Accelerate** hackathon (submission deadline 7 Dec 2026, 23:59 UTC).

## The problem

Raffles, giveaways and whitelist draws are everywhere in Web3, and almost all of them ask users to trust an off-chain picker: a server script, a screenshot of a randomizer, or a blockhash trick nobody can replay. When the prize is real money, "trust us" is the weakest part of the product.

## What TapeDraw does

TapeDraw settles a draw with a **TapeOut circuit taped out on an existing X Layer processor**. The draw inputs (the participant set commitment and the round seed) are fed to the circuit; the circuit's output is the verdict. A Solidity contract on X Layer calls the processor's `eval()` to read that verdict and settles the draw on-chain. Anyone can re-run the same circuit with the same inputs and independently verify the outcome — the draw is auditable, not just promised.

- **Campaigns** (token launches, NFT mints, community rewards) get provably fair draws they can point to.
- **Players** get a draw they can verify themselves instead of trusting an organizer.

The web frontend reads the live contract and independently re-computes every verdict in the browser. (A DeWEB container publication via HashPort is prepared as the next step — see Status; the app itself is live at the access link below.)

## How it uses TapeOut

- One small verdict circuit (16 inputs, 8 outputs, 715 NAND gates) taped out on an existing X Layer processor — no new processor deployment needed.
- The settlement contract reads the circuit result through the processor's `eval()` interface (the pattern already proven on X Layer by Stego's WITHDRAW_GUARD_V1).
- The verdict netlist was proven correct against its plain-arithmetic specification on **all 65,536 possible inputs** before tape-out, and the taped on-chain netlist's keccak256 matches the verified local build exactly.
- Frontend: a dependency-free web app (`app/`) that reads the live round from the contract and re-verifies draw results client-side.

## Target users & revenue model

- **Organizers** pay a small per-draw fee (in OKB or stablecoins) to run a verifiable draw — cheaper than the reputational cost of a disputed giveaway, and reusable across campaigns.
- **Players** enter draws for free or with a ticket; verification is free forever.

## Status

**Phase 2 landed on X Layer mainnet (2 Dec 2026) — the full loop is live:**

- **Verdict circuit `TAPEDRAW_VERDICT_V1`: circuit #3** on processor
  `0x632910a79EeE7fA99e99695510aA95dDee6ef771` (TapeOut factory index **396**)
  ([explorer](https://www.okx.com/web3/explorer/xlayer/address/0x632910a79EeE7fA99e99695510aA95dDee6ef771)).
  16 inputs / 8 outputs / **715 NAND gates**; netlist keccak256
  `0x25e6bc682c5a64bff72ccad6ecff69077a681387378ea8f95773283edee40ef7`.
  Spec: `s=(a+b)&255; d=a^b; p=(s*61)&255; q=(d*23)&255; m=p^q^rotl(s,3)^rotl(d,5); out=((m*191)&255)^rotl(m,5)^a`
  — exhaustively verified 65,536/65,536 against this spec, output histogram flat (238–276 per byte).
  Tape-out tx `0x00402df03a90fdb37f83048fd0d366cd80cbd5c8eb7f0537db69a55ec5cfa1f9` (a 3-gate rehearsal
  circuit, #2, was taped and verified first: tx `0x7a2a51e61e4af2eb80226a743815dc38c1b112ca7c5f8d67ed24ec4d76721e2f`).
- **Settlement contract `TapeDraw`:** `0xCFeD34b8a391bE7b225001fb6d8E19Cf968BA0d0`
  ([explorer](https://www.okx.com/web3/explorer/xlayer/address/0xCFeD34b8a391bE7b225001fb6d8E19Cf968BA0d0)) —
  source in `contracts/TapeDraw.sol`. Re-pointed to the circuit above via `setCircuit`
  (tx `0xcd7b01485612ed881a140c1519ded26949ca6ba3dd0812fb47f2025cbe4891fe`).
- **Live demo round #1, settled on-chain:** 3 tickets × 0.001 OKB → draw
  (tx `0xb6b8a8a2b1ec942501d0d908d9ea24967a6a39c10f0902d9f8096c7deff0f184`) fed entropy bytes
  `0x3bd4` to the circuit, which returned `0x07`; `7 % 3 = ticket #1`; the winner claimed the
  0.003 OKB pot (tx `0x4a175172cf75e2ca37e5398a756dec519ff7920b49d2ccfe161f24a2d2d59227`).
  The circuit output matches the independent reference implementation (`reference(59, 212) = 7`).
- **Web app:** `app/index.html` — live round status, ticket entry via wallet, draw/claim,
  and in-browser re-verification of every verdict.
  Access: https://cdn.jsdelivr.net/gh/alvinebintang24/tapedraw@main/app/index.html
- **DeWEB note:** publishing the same app into a circuit container goes through the
  HashPort / tapeout.space publisher, which is a wallet-signed web flow; the container
  publication is the one remaining ecosystem step and is documented in the phase-2 report.
- **Host-processor note:** the originally planned host (factory #470) now prices transistor
  mints in $BEM (flat 0.01 BEM per mint call, pulled by allowance), so the circuit was taped
  on factory #396 instead — same shared TapeOut implementation, mint price 0, flat
  0.0013 OKB mint fee. Total phase-2 on-chain spend: **0.00403 OKB**.

**Phase 1 (earlier, 2 Dec 2026):** settlement contract deployed and wiring-proven against
Stego's live WITHDRAW_GUARD_V1 circuit (processor `0x0d90BA20B57D63b8eEA92d674ef87284B2EB290C`,
circuit #1): `verdictFor([0, 20])` through TapeDraw returned `0x00`, identical to a direct
processor eval. Verified protocol facts: TapeOut factory
`0x1f09daefa827f02cbb40967cc91b259763760761` (471+ processors), market
`0xd89f358c48a7B632c9845af2a02A32eB90DD75DB` (1% fee).

Repository contents:

1. `contracts/` — the X Layer settlement contract that reads the circuit verdict via `eval()`.
2. `circuits/` — the verdict circuit builder + reference spec (`tapedraw-verdict.mjs`), the
   netlist library, and the tape-out record (`out/TAPEDRAW_VERDICT_V1.json`).
3. `app/` — the web frontend (single dependency-free HTML file).

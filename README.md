# TapeDraw

**A verifiable raffle for the X Layer ecosystem — the winner is decided by a TapeOut circuit, not by a server.**

Entry for the **X Layer TapeOut Accelerate** hackathon (submission deadline 7 Dec 2026, 23:59 UTC).

## The problem

Raffles, giveaways and whitelist draws are everywhere in Web3, and almost all of them ask users to trust an off-chain picker: a server script, a screenshot of a randomizer, or a blockhash trick nobody can replay. When the prize is real money, "trust us" is the weakest part of the product.

## What TapeDraw does

TapeDraw settles a draw with a **TapeOut circuit taped out on an existing X Layer processor**. The draw inputs (the participant set commitment and the round seed) are fed to the circuit; the circuit's output is the verdict. A Solidity contract on X Layer calls the processor's `eval()` to read that verdict and settles the draw on-chain. Anyone can re-run the same circuit with the same inputs and independently verify the outcome — the draw is auditable, not just promised.

- **Campaigns** (token launches, NFT mints, community rewards) get provably fair draws they can point to.
- **Players** get a draw they can verify themselves instead of trusting an organizer.

The frontend is delivered through **DeWEB** (website stored in TapeOut circuit containers, read and verified by the TapeKit kernel), so the entry uses both TapeOut circuits and the DeWEB stack.

## How it uses TapeOut

- One small verdict circuit (≤16 inputs) taped out via the TapeOut canvas on an existing X Layer processor — no new processor deployment needed.
- The settlement contract reads the circuit result through the processor's `eval()` interface (the pattern already proven on X Layer by Stego's WITHDRAW_GUARD_V1).
- Frontend hosted as a DeWEB deployment.

## Target users & revenue model

- **Organizers** pay a small per-draw fee (in OKB or stablecoins) to run a verifiable draw — cheaper than the reputational cost of a disputed giveaway, and reusable across campaigns.
- **Players** enter draws for free or with a ticket; verification is free forever.

## Status

**Phase 1 landed on X Layer mainnet (2 Dec 2026):**

- **Settlement contract `TapeDraw`:** `0xCFeD34b8a391bE7b225001fb6d8E19Cf968BA0d0`
  ([explorer](https://www.okx.com/web3/explorer/xlayer/address/0xCFeD34b8a391bE7b225001fb6d8E19Cf968BA0d0)) —
  source in `contracts/TapeDraw.sol`. Enter / draw / claim flow with the winner decided by
  `processor.eval(circuitId, input)`: `winningIndex = output[0] % entrants.length`.
- **Wiring proof:** the contract is currently pointed at a verified live circuit — the Stego
  processor `0x0d90BA20B57D63b8eEA92d674ef87284B2EB290C`, circuit #1 (WITHDRAW_GUARD_V1,
  16 inputs / 2 outputs / 112 gates). Reading `verdictFor([0, 20])` through TapeDraw returns
  the circuit's own verdict (`0x00`), identical to calling the processor directly.
- **Verified protocol facts:** TapeOut factory `0x1f09daefa827f02cbb40967cc91b259763760761`
  (471 processors registered), market `0xd89f358c48a7B632c9845af2a02A32eB90DD75DB` (1% fee).

**Next (phase 2):** tape out TapeDraw's own ≤16-input verdict circuit on an existing
processor and re-point the contract with `setCircuit()`; publish the frontend via DeWEB;
record the demo video; submit the hackathon form.

Repository contents, in order:

1. `contracts/` — the X Layer settlement contract that reads the circuit verdict via `eval()`.
2. `circuit/` — the verdict circuit design and its tape-out record (processor + circuit ID). *(phase 2)*
3. `web/` — the DeWEB frontend source. *(phase 2)*
4. `docs/` — how to re-run the circuit and verify a draw yourself. *(phase 2)*

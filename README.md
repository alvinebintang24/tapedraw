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

In active development for the hackathon. This repository will hold, in order:

1. `contracts/` — the X Layer settlement contract that reads the circuit verdict via `eval()`.
2. `circuit/` — the verdict circuit design and its tape-out record (processor + circuit ID).
3. `web/` — the DeWEB frontend source.
4. `docs/` — how to re-run the circuit and verify a draw yourself.

Contract addresses, the circuit ID and the live access link are added here as each piece lands on X Layer mainnet.

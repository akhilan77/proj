MythX integration placeholder
=============================

This repository reserves this file for MythX/Scribble integration notes. Suggested workflow:

- Install tools:
  - `npm i -D @consensys/solidity-metrics @consensys/legendary mythxjs`
- Authenticate with MythX and run analysis on build artifacts.
- Store API tokens in CI secrets; never commit.

Example command outline (to be adapted as MythX evolves):

1. `hardhat compile`
2. Use MythX client to push bytecode + AST for `contracts/FsmContract.sol`.
3. Record results in CI artifacts.



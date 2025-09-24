FSM Smart Contract System (Hardhat)
===================================

How to run locally
------------------
- Install: `npm ci`
- Compile: `npx hardhat compile`
- Test: `npx hardhat test`
- Coverage: `npx hardhat coverage`
- Local deploy: `npm run deploy:local` (runs against Hardhat network)
- Testnet deploy (Sepolia):
  - Set `.env` from `.env.example`
  - `npm run deploy:sepolia`

Overview
--------
This repo implements a production-grade Finite State Machine (FSM) pattern for EVM using Solidity ^0.8.20 with strong role-based controls, explicit transition rules, events, and tests. The FSM uses an `enum` and a bitmap mapping to encode allowed transitions efficiently.

Contracts
---------
- `contracts/FsmContract.sol`: Core FSM using OpenZeppelin `Ownable`, `AccessControl`, and `ReentrancyGuard`.
- `contracts/FsmStateMachineLib.sol`: Bitmap-based helper for allowed transitions.
- `contracts/UpgradeableFsmContract.sol`: Transparent proxy-ready initializer variant.

States and transitions
----------------------
Enum: `Init, Pending, Active, Paused, Completed, Cancelled`.

Allowed transitions (default):
- Init -> Pending
- Pending -> Active
- Pending -> Cancelled
- Active -> Paused
- Paused -> Active
- Active -> Completed
- Any -> Cancelled (restricted by admin/owner)

Mermaid diagram: see `diagrams/fsm-diagram.mmd`.

Roles & security
----------------
- Owner: full control, can execute transitions and admin actions.
- `DEFAULT_ADMIN_ROLE`: admin; can toggle kill switch and cancel.
- `EXECUTOR_ROLE`: allowed to progress business transitions.
- `PAUSER_ROLE`: allowed to pause when Active.
- Reentrancy protected transitions; kill switch blocks non-admin transitions.

Events
------
- `StateTransition(State from, State to, address triggeredBy, uint256 timestamp, bytes32 metadataHash)`
- `KillSwitch(bool engaged, address by, uint256 timestamp)`

API highlights
--------------
- `state()` -> current `State`.
- `canTransitionTo(State)` -> bool.
- `allowedTransitions()` -> `State[]` of possible next states.
- Transition functions: `toPending`, `toActive`, `pause`, `unpause`, `complete`, `cancel`.

Design trade-offs
-----------------
- Uses readable dedicated functions for key transitions (clear permissions) instead of a single generic `transition(State)` entrypoint. Internally uses `_transitionTo(State, bytes32)` to centralize checks and events.
- Bitmap encoding of rules keeps storage and checks efficient while staying simple.

Testing
-------
- Mocha/Chai tests in `test/` cover success/failure paths, roles, and gas snapshots. Target coverage ≥90% with `solidity-coverage`.

Static analysis
---------------
- `solhint` linting via `npm run lint` and CI.
- Slither job in CI using `tools/slither-config.json`.
- MythX placeholder in `tools/mythx-config.md`.

Deployment
----------
- `scripts/deploy_local.js` deploys to local Hardhat network.
- `scripts/deploy_testnet.js` deploys to Sepolia using `.env` credentials. Exposes env vars for role addresses.

Extensibility
-------------
- To customize transitions, modify `_setDefaultTransitions()` or introduce a constructor/initializer that sets rules via `FsmStateMachineLib.setAllowed`.
- To add states, append to the enum and update the bitmaps accordingly.

Example ethers.js snippet
-------------------------
```js
const fsm = await ethers.getContractAt('FsmContract', address);
await fsm.toPending(ethers.constants.HashZero);
await fsm.toActive(ethers.constants.HashZero);
```

State descriptions
------------------
- Init: Contract constructed; pending setup.
- Pending: Awaiting activation conditions.
- Active: Normal operation.
- Paused: Temporarily halted; can resume to Active.
- Completed: Terminal success state.
- Cancelled: Terminal failure/abort state (admin-only entry in practice).

CI
--
GitHub Actions runs compile, lint, test, coverage, and Slither on PRs.



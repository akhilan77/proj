Security Notes
==============

Threat model & considerations
----------------------------
- Unauthorized transitions: mitigated via `Ownable` + `AccessControl` role checks.
- Reentrancy: external-facing transitions use `ReentrancyGuard`.
- Stuck states: explicit allowed transitions and `cancel` path by admin.
- Kill switch: admin/owner can block non-admin transitions during incidents.

Testing approach
----------------
- Unit tests validate each state transition and role path.
- Negative tests ensure reverts with custom errors for invalid transitions and permissions.
- Gas tests track costs for common flows.

Recommended audit checklist
---------------------------
- Verify role assignments during deployment and upgrades.
- Confirm `_setDefaultTransitions()` matches intended workflow.
- Review event coverage for off-chain auditing.
- Confirm no dangerous external calls exist in transition paths.
- Validate upgrade governance for `UpgradeableFsmContract`.

Tooling
-------
- `solhint`, `slither`, coverage in CI; MythX placeholder for deeper analysis.



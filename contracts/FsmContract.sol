// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {FsmStateMachineLib} from "./FsmStateMachineLib.sol";

/// @title FsmContract
/// @notice A role-gated finite state machine contract with explicit transition rules and events.
/// @dev Transitions are enforced via a bitmap mapping for gas-efficiency.
contract FsmContract is Ownable, AccessControl, ReentrancyGuard {
    using FsmStateMachineLib for FsmStateMachineLib.TransitionMap;

    // ---------- Roles ----------
    bytes32 public constant EXECUTOR_ROLE = keccak256("EXECUTOR_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    // ---------- Errors ----------
    error InvalidTransition(uint8 from, uint8 to);
    error NotInState(uint8 expected, uint8 actual);
    error AlreadyInState(uint8 state);
    error Unauthorized();
    error KillSwitchEngaged();

    // ---------- Events ----------
    /// @notice Emitted on every successful state transition.
    event StateTransition(State indexed from, State indexed to, address indexed triggeredBy, uint256 timestamp, bytes32 metadataHash);
    /// @notice Emitted when kill switch is toggled.
    event KillSwitch(bool engaged, address indexed by, uint256 timestamp);

    // ---------- FSM ----------
    enum State { Init, Pending, Active, Paused, Completed, Cancelled }

    State private _state;
    FsmStateMachineLib.TransitionMap private _allowed;
    bool public killSwitchEngaged;

    /// @notice Modifier to restrict function execution to a specific state.
    modifier onlyInState(State expected) {
        if (_state != expected) revert NotInState(uint8(expected), uint8(_state));
        _;
    }

    /// @notice Modifier to restrict to owner or executor.
    modifier onlyExecutorOrOwner() {
        if (owner() != _msgSender() && !hasRole(EXECUTOR_ROLE, _msgSender())) revert Unauthorized();
        _;
    }

    /// @notice Modifier to restrict to admin (DEFAULT_ADMIN_ROLE) or owner.
    modifier onlyAdminOrOwner() {
        if (owner() != _msgSender() && !hasRole(DEFAULT_ADMIN_ROLE, _msgSender())) revert Unauthorized();
        _;
    }

    constructor(address initialOwner, address admin, address executor, address pauser) Ownable(initialOwner) {
        // Setup roles
        _grantRole(DEFAULT_ADMIN_ROLE, admin == address(0) ? initialOwner : admin);
        if (executor != address(0)) _grantRole(EXECUTOR_ROLE, executor);
        if (pauser != address(0)) _grantRole(PAUSER_ROLE, pauser);

        // Initial state
        _state = State.Init;

        // Allowed transitions (can be customized in derived contracts or via constructor in future versions)
        _setDefaultTransitions();
    }

    /// @notice Initialize default transition rules.
    function _setDefaultTransitions() internal {
        // Init -> Pending
        _allowed.setAllowed(uint8(State.Init), uint8(State.Pending), true);
        // Pending -> Active | Cancelled
        _allowed.setAllowed(uint8(State.Pending), uint8(State.Active), true);
        _allowed.setAllowed(uint8(State.Pending), uint8(State.Cancelled), true);
        // Active -> Paused | Completed
        _allowed.setAllowed(uint8(State.Active), uint8(State.Paused), true);
        _allowed.setAllowed(uint8(State.Active), uint8(State.Completed), true);
        // Paused -> Active
        _allowed.setAllowed(uint8(State.Paused), uint8(State.Active), true);
        // Any -> Cancelled (enforced via role checks in transition)
        _allowed.setAllowed(uint8(State.Init), uint8(State.Cancelled), true);
        _allowed.setAllowed(uint8(State.Active), uint8(State.Cancelled), true);
        _allowed.setAllowed(uint8(State.Paused), uint8(State.Cancelled), true);
        _allowed.setAllowed(uint8(State.Completed), uint8(State.Cancelled), true);
    }

    // ---------- Views ----------

    /// @notice Get the current state.
    function state() external view returns (State) { return _state; }

    /// @notice Returns whether a transition from current state to `to` is allowed by rule set.
    function canTransitionTo(State to) public view returns (bool) {
        return _allowed.isAllowed(uint8(_state), uint8(to));
    }

    /// @notice Get all allowed destination states from the current state.
    function allowedTransitions() external view returns (State[] memory) {
        uint8 maxStates = uint8(State.Cancelled) + 1;
        uint8[] memory list = _allowed.getAllowedToList(uint8(_state), maxStates);
        State[] memory out = new State[](list.length);
        for (uint256 i = 0; i < list.length; i++) {
            out[i] = State(list[i]);
        }
        return out;
    }

    // ---------- Admin Controls ----------

    /// @notice Toggle the kill switch. When engaged, blocks non-admin transitions.
    /// @dev Only owner or admin can toggle.
    function toggleKillSwitch(bool engaged) external onlyAdminOrOwner {
        killSwitchEngaged = engaged;
        emit KillSwitch(engaged, _msgSender(), block.timestamp);
    }

    // ---------- Transitions ----------

    /// @notice Internal function to execute a transition after validation.
    function _transitionTo(State next, bytes32 metadataHash) internal {
        State old = _state;
        if (old == next) revert AlreadyInState(uint8(next));
        if (!_allowed.isAllowed(uint8(old), uint8(next))) revert InvalidTransition(uint8(old), uint8(next));
        _state = next;
        emit StateTransition(old, next, _msgSender(), block.timestamp, metadataHash);
    }

    /// @notice Transition: Init -> Pending.
    function toPending(bytes32 metadataHash) external nonReentrant onlyExecutorOrOwner onlyInState(State.Init) {
        if (killSwitchEngaged) revert KillSwitchEngaged();
        _transitionTo(State.Pending, metadataHash);
    }

    /// @notice Transition: Pending -> Active.
    function toActive(bytes32 metadataHash) external nonReentrant onlyExecutorOrOwner onlyInState(State.Pending) {
        if (killSwitchEngaged) revert KillSwitchEngaged();
        _transitionTo(State.Active, metadataHash);
    }

    /// @notice Transition: Active -> Paused.
    function pause(bytes32 metadataHash) external nonReentrant {
        if (!hasRole(PAUSER_ROLE, _msgSender()) && owner() != _msgSender()) revert Unauthorized();
        if (killSwitchEngaged) revert KillSwitchEngaged();
        if (_state != State.Active) revert NotInState(uint8(State.Active), uint8(_state));
        _transitionTo(State.Paused, metadataHash);
    }

    /// @notice Transition: Paused -> Active.
    function unpause(bytes32 metadataHash) external nonReentrant onlyExecutorOrOwner onlyInState(State.Paused) {
        if (killSwitchEngaged) revert KillSwitchEngaged();
        _transitionTo(State.Active, metadataHash);
    }

    /// @notice Transition: Active -> Completed.
    function complete(bytes32 metadataHash) external nonReentrant onlyExecutorOrOwner onlyInState(State.Active) {
        if (killSwitchEngaged) revert KillSwitchEngaged();
        _transitionTo(State.Completed, metadataHash);
    }

    /// @notice Transition: Pending -> Cancelled or Any -> Cancelled (if allowed by rules) with admin checks.
    function cancel(bytes32 metadataHash) external nonReentrant {
        // Only admin or owner may cancel from any state
        if (owner() != _msgSender() && !hasRole(DEFAULT_ADMIN_ROLE, _msgSender())) revert Unauthorized();
        _transitionTo(State.Cancelled, metadataHash);
    }
}



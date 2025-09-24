// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {FsmStateMachineLib} from "./FsmStateMachineLib.sol";

/// @title UpgradeableFsmContract
/// @notice Upgradeable variant using OpenZeppelin Transparent Proxy pattern initializer.
contract UpgradeableFsmContract is Initializable, OwnableUpgradeable, AccessControlUpgradeable, ReentrancyGuardUpgradeable {
    using FsmStateMachineLib for FsmStateMachineLib.TransitionMap;

    bytes32 public constant EXECUTOR_ROLE = keccak256("EXECUTOR_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    error InvalidTransition(uint8 from, uint8 to);
    error NotInState(uint8 expected, uint8 actual);
    error AlreadyInState(uint8 state);
    error Unauthorized();
    error KillSwitchEngaged();

    event StateTransition(State indexed from, State indexed to, address indexed triggeredBy, uint256 timestamp, bytes32 metadataHash);
    event KillSwitch(bool engaged, address indexed by, uint256 timestamp);

    enum State { Init, Pending, Active, Paused, Completed, Cancelled }

    State private _state;
    FsmStateMachineLib.TransitionMap private _allowed;
    bool public killSwitchEngaged;

    modifier onlyInState(State expected) {
        if (_state != expected) revert NotInState(uint8(expected), uint8(_state));
        _;
    }

    modifier onlyExecutorOrOwner() {
        if (owner() != _msgSender() && !hasRole(EXECUTOR_ROLE, _msgSender())) revert Unauthorized();
        _;
    }

    modifier onlyAdminOrOwner() {
        if (owner() != _msgSender() && !hasRole(DEFAULT_ADMIN_ROLE, _msgSender())) revert Unauthorized();
        _;
    }

    function initialize(address initialOwner, address admin, address executor, address pauser) external initializer {
        __Ownable_init(initialOwner);
        __AccessControl_init();
        __ReentrancyGuard_init();

        _grantRole(DEFAULT_ADMIN_ROLE, admin == address(0) ? initialOwner : admin);
        if (executor != address(0)) _grantRole(EXECUTOR_ROLE, executor);
        if (pauser != address(0)) _grantRole(PAUSER_ROLE, pauser);

        _state = State.Init;
        _setDefaultTransitions();
    }

    function _setDefaultTransitions() internal {
        _allowed.setAllowed(uint8(State.Init), uint8(State.Pending), true);
        _allowed.setAllowed(uint8(State.Pending), uint8(State.Active), true);
        _allowed.setAllowed(uint8(State.Pending), uint8(State.Cancelled), true);
        _allowed.setAllowed(uint8(State.Active), uint8(State.Paused), true);
        _allowed.setAllowed(uint8(State.Active), uint8(State.Completed), true);
        _allowed.setAllowed(uint8(State.Paused), uint8(State.Active), true);
        _allowed.setAllowed(uint8(State.Init), uint8(State.Cancelled), true);
        _allowed.setAllowed(uint8(State.Active), uint8(State.Cancelled), true);
        _allowed.setAllowed(uint8(State.Paused), uint8(State.Cancelled), true);
        _allowed.setAllowed(uint8(State.Completed), uint8(State.Cancelled), true);
    }

    function state() external view returns (State) { return _state; }

    function canTransitionTo(State to) public view returns (bool) {
        return _allowed.isAllowed(uint8(_state), uint8(to));
    }

    function allowedTransitions() external view returns (State[] memory) {
        uint8 maxStates = uint8(State.Cancelled) + 1;
        uint8[] memory list = _allowed.getAllowedToList(uint8(_state), maxStates);
        State[] memory out = new State[](list.length);
        for (uint256 i = 0; i < list.length; i++) {
            out[i] = State(list[i]);
        }
        return out;
    }

    function toggleKillSwitch(bool engaged) external onlyAdminOrOwner {
        killSwitchEngaged = engaged;
        emit KillSwitch(engaged, _msgSender(), block.timestamp);
    }

    function _transitionTo(State next, bytes32 metadataHash) internal {
        State old = _state;
        if (old == next) revert AlreadyInState(uint8(next));
        if (!_allowed.isAllowed(uint8(old), uint8(next))) revert InvalidTransition(uint8(old), uint8(next));
        _state = next;
        emit StateTransition(old, next, _msgSender(), block.timestamp, metadataHash);
    }

    function toPending(bytes32 metadataHash) external nonReentrant onlyExecutorOrOwner onlyInState(State.Init) {
        if (killSwitchEngaged) revert KillSwitchEngaged();
        _transitionTo(State.Pending, metadataHash);
    }

    function toActive(bytes32 metadataHash) external nonReentrant onlyExecutorOrOwner onlyInState(State.Pending) {
        if (killSwitchEngaged) revert KillSwitchEngaged();
        _transitionTo(State.Active, metadataHash);
    }

    function pause(bytes32 metadataHash) external nonReentrant {
        if (!hasRole(PAUSER_ROLE, _msgSender()) && owner() != _msgSender()) revert Unauthorized();
        if (killSwitchEngaged) revert KillSwitchEngaged();
        if (_state != State.Active) revert NotInState(uint8(State.Active), uint8(_state));
        _transitionTo(State.Paused, metadataHash);
    }

    function unpause(bytes32 metadataHash) external nonReentrant onlyExecutorOrOwner onlyInState(State.Paused) {
        if (killSwitchEngaged) revert KillSwitchEngaged();
        _transitionTo(State.Active, metadataHash);
    }

    function complete(bytes32 metadataHash) external nonReentrant onlyExecutorOrOwner onlyInState(State.Active) {
        if (killSwitchEngaged) revert KillSwitchEngaged();
        _transitionTo(State.Completed, metadataHash);
    }

    function cancel(bytes32 metadataHash) external nonReentrant {
        if (owner() != _msgSender() && !hasRole(DEFAULT_ADMIN_ROLE, _msgSender())) revert Unauthorized();
        _transitionTo(State.Cancelled, metadataHash);
    }
}



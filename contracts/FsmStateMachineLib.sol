// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title FsmStateMachineLib
/// @notice Helper library to manage allowed FSM transitions using bitmaps for gas-efficient checks.
library FsmStateMachineLib {
    /// @dev Each `from` state maps to a bitmap whose bits indicate allowed `to` states.
    struct TransitionMap {
        mapping(uint8 => uint256) toBitmapByFrom;
    }

    /// @notice Set or unset an allowed transition between two states.
    /// @param map The transition map storage reference.
    /// @param from The source state id.
    /// @param to The destination state id.
    /// @param allowed Whether the transition is allowed.
    function setAllowed(
        TransitionMap storage map,
        uint8 from,
        uint8 to,
        bool allowed
    ) internal {
        uint256 mask = 1 << to;
        if (allowed) {
            map.toBitmapByFrom[from] |= mask;
        } else {
            map.toBitmapByFrom[from] &= ~mask;
        }
    }

    /// @notice Check if a transition is allowed.
    function isAllowed(TransitionMap storage map, uint8 from, uint8 to) internal view returns (bool) {
        return (map.toBitmapByFrom[from] & (1 << to)) != 0;
    }

    /// @notice Get all allowed `to` states for a given `from` as a dynamic array.
    function getAllowedToList(TransitionMap storage map, uint8 from, uint8 maxStates)
        internal
        view
        returns (uint8[] memory list)
    {
        // maxStates is used by callers to bound the enum domain size.
        uint256 bitmap = map.toBitmapByFrom[from];
        uint256 count;
        for (uint8 i = 0; i < maxStates; i++) {
            if ((bitmap & (1 << i)) != 0) count++;
        }
        list = new uint8[](count);
        uint256 idx;
        for (uint8 i = 0; i < maxStates; i++) {
            if ((bitmap & (1 << i)) != 0) {
                list[idx++] = i;
            }
        }
    }
}



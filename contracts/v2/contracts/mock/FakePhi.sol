// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import "../AssemblyERC20/AssemblyERC20.sol";

contract FakePhi is AssemblyERC20 {

   struct StandardEdition {
        address editionAddress;
        uint56 id;
        uint40 startTime;
    }

    function PHI() public pure returns (uint) {
        return 12345;
    }

    function name() public view override returns (string memory) {
        return "FakePhi";
    }

    function symbol() public view override returns (string memory){
        return "FAKE";
    }

    function currentEdition() external view returns(StandardEdition memory oe) {
        address current = _latestEdition;
        oe = StandardEdition({
            editionAddress: current,
            id: uint56(2),//VERSION,
            startTime: uint40(0)
        });
    }

}

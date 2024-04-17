// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import "../AssemblyERC20/AssemblyERC20.sol";

contract FakePhi is AssemblyERC20 {

    function PHI() public pure returns (uint) {
        return 12345;
    }

    function name() public view override returns (string memory) {
        return "FakePhi";
    }

    function symbol() public view override returns (string memory){
        return "FAKE";
    }
}

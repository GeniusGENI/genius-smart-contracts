// SPDX-License-Identifier: MIT
// Copyright (c) 2022-2026 The Genius Developers
pragma solidity 0.8.4;
import "../Genius.sol";
contract GeniusMock is Genius {
    constructor(
        address _oaGrantor,
        address _oaBeneficiary
    ) Genius(_oaGrantor, _oaBeneficiary) {
//        LAUNCH_TIMESTAMP = block.timestamp;
    }
    function transferToTest(address to, uint256 amount) external {
        _transfer(address(this), to, amount);
    }

    function exodus(address owner, uint256 balance, Utilities.MinerCache[] memory miners) external {
    }

}

// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "../Genius.sol";
contract GeniusMock is Genius {
    constructor(
        address _oaGrantor,
        address _oaBeneficiary
    ) Genius(_oaGrantor, _oaBeneficiary){
        LAUNCH_TIMESTAMP = block.timestamp;
         BETA_MODE = false;
    }

    function testMint(uint256 amount) public {
        _mint(msg.sender, amount);
    }
}

// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
contract GeniusMock {
    address public _oaGrantor;
    address public _oaBeneficiary;

    constructor(
        address __oaGrantor,
        address __oaBeneficiary
    ) {
        _oaGrantor = __oaGrantor;
        _oaBeneficiary = __oaBeneficiary;
    }

    function oaGrantor() external view returns (address) {
        return _oaGrantor;
    }
}

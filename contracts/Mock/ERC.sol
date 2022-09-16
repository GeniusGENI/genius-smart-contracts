// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract ERC is ERC20{
    string _name = "ERC";
    string _symbol = "ERC";
    uint supply = 1000000000000000000000000000;
    constructor() ERC20(_name, _symbol){
        _mint(msg.sender, supply);
    }
}
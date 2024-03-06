// SPDX-License-Identifier: MIT
// This contract wont be succcessful in griefing because genius does not send native coins

pragma solidity ^0.8.0;

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function approve(address spender, uint256 amount) external returns (bool);
}

interface IAuction {
    function firstBid(uint256 index) external;
    function bid(uint256 index, uint256 _bid) external;
}

contract Griefer {
    address public target;
    IERC20 public token;

    constructor(address _target, address _token) {
        target = _target;
        token = IERC20(_token);
    }

    function firstBid(uint256 index) external {
        token.approve(target, type(uint256).max);
        IAuction(target).firstBid(index);
    }

    function bid(uint256 index, uint256 _bid) external {
        token.approve(target, type(uint256).max);
        IAuction(target).bid(index, _bid);
    }

    // Fallback function to revert when receiving tokens.
    fallback() external {
        revert("Griefer: Reverting token transfer");
    }
}

// SPDX-License-Identifier: UNLICENSED

pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract WrappedEther is ERC20 {

    uint256 constant public tokenAmount = 1000 * 10 ** 18;

    constructor() ERC20("Wrapped Ether", "WETH") {
        _mint(address(this), 6900000000 * 10 ** 18);
        _mint(msg.sender, 10000 * 10 ** 18);
    }

    function requestTokens() public {
        ERC20(address(this)).transfer(msg.sender, tokenAmount);
    }
}

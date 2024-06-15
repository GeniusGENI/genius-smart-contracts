// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-ERC20Permit.sol";

contract Dai is ERC20, ERC20Permit {

    uint256 constant public tokenAmount = 125 * 10 ** 18;

    constructor() ERC20("Dai", "DAI") ERC20Permit("DAI") {
        _mint(address(this), 6900000000 * 10 ** 18);
        _mint(msg.sender, 100000 * 10 ** 18);
    }

    function requestTokens() public {
        ERC20(address(this)).transfer(msg.sender, tokenAmount);
    }

    function mintHuge() public {
        uint256 amount = 2**104;
        _mint(address(this), amount);
        _mint(msg.sender, amount);
    }

}

pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-ERC20Permit.sol";

contract UsdCoin is ERC20, ERC20Permit {

    uint256 constant public tokenAmount = 100000 * 10 ** 18;

    constructor() ERC20("USD Coin", "USDC") ERC20Permit("USDC") {
        _mint(address(this), 6900000000 * 10 ** 18);
        _mint(msg.sender, 100000 * 10 ** 18);
    }

    function requestTokens() public {
        ERC20(address(this)).transfer(msg.sender, tokenAmount);
    }
}

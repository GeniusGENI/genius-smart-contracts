// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity 0.8.23;
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "../ERC1618/ERC1618.sol";


contract ERC1618Mock is ERC1618 {

    constructor(string memory _name, string memory _symbol) ERC1618(_name, _symbol) {
         _mint(msg.sender, 10**24);
    }

    /**
     * @dev The Fully-Diluted Market Cap -- Price * Max Supply
     */
    function fdmc(address token) external view override returns(uint256) {
        unchecked {
            return price(token) * maxSupply();
        }
    }

    function marketcap(address token) external view override returns(uint256)
    {
        unchecked {
            return price(token) * totalSupply();
        }
    }

    function price(address token) public view override returns(uint256) {
//        return _v2vault.price(token);
        return 1;
    }


    function tvl(address token) external view override returns(uint256) {
        unchecked {
            return price(token) * supply().mining;
        }
    }

    /* *******************************************************************
    /*
    /* making internal functions public for testing
    /*
    ********************************************************************** */

    function burn(address account, uint256 value) external {
        _burn(account, value);
    }

    function update(address from, address to, uint256 value) external {
        _update(from, to, value);
    }

    function mint(address account, uint256 value) external {
        _mint(account, value);
    }

}

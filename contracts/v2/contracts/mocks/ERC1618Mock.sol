// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity 0.8.26;
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "../ERC1618/ERC1618.sol";

    /* *******************************************************************
    /*
    /* DO NOT USE THIS CONTRACT IN PRODUCTION
    /*
    ********************************************************************** */


contract ERC1618Mock is ERC1618 {

    constructor(string memory _name, string memory _symbol,  address _exiledAccount, address _miningAccount
        ) ERC1618(_name, _symbol, _exiledAccount,_miningAccount) {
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

    function price(address token) public pure override returns(uint256) {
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
    /* Overpowered external functions to test internal functions
    /*
    ********************************************************************** */


    function mint(address account, uint256 value) external {
        _mint(account, value);
    }

    function burn(address account, uint256 value) external {
        _burn(account, value);
    }

    function lock(address from, uint256 value) external {
        _lock(from, value);
    }

    function unlock(address to, uint256 value) external {
        _unlock(to, value);
    }

    function exile(address account, uint256 value) external {
        _exile(account, value);
    }

    function lockExiled(uint256 value) external {
        _lockExiled(value);
    }

    function update(address from, address to, uint256 value) external {
        _update(from, to, value);
    }

    function virtualSupply() public pure override returns(uint256) {
        return 0;
    }

    function batch(AccountingEntry[] memory journal, TransferEvent[] memory t) external {
        return _batch(journal,t);
    }

    function batchTxFrom(BatchTxFrom[] calldata txs) public returns(bool) {
        return _batchTxFrom(txs);
    }

    function admit(address to, uint256 value) public {
        _admit(to, value);
    }

    function burnMining(uint256 amount) external {
        _burnMining(amount);
    }

//
//    function overageBits(SupplyAccounting memory s) external pure {
//        return _overageBits(s);
//    }


}

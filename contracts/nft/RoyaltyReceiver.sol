// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

interface IGenius {
    function oaGrantor() external view returns (address);

    function oaBeneficiary() external view returns (address);
}

contract RoyaltyReceiver is ReentrancyGuard {
    using SafeERC20 for IERC20;

    // Errors
    error ErrorReleaseTokens();
    error ErrorNotAllowed();
    error ErrorNullAddress();

    // Events
    event Log(string funcCode);
    event TokenTransferred(IERC20 token, address to, uint256 amount);

    // Constants
    string public constant RECEIVE_CODE = "receive";
    string public constant FALLBACK_CODE = "fallback";

    /**
     * @dev Fallback function must be declared as external
     */
    fallback() external payable {
        // send / transfer (forwards 2300 gas to this fallback function)
        // call (forwards all of the gas)
        emit Log(FALLBACK_CODE);
    }

    /**
     * @dev Receive is a variant of fallback that is triggered when msg.data is empty
     */
    receive() external payable {
        emit Log(RECEIVE_CODE);
    }

    IGenius geniContract;

    // Payable constructor can receive Ether
    constructor(address _geniAddress) payable {
        if (_geniAddress == address(0)) {
            revert ErrorNullAddress();
        }
        geniContract = IGenius(_geniAddress);
    }

    /**
     * @dev Helper function to check the balance of this contract
     */
    function getBalance(IERC20 tokenAddress) public view returns (uint256) {
        if (address(tokenAddress) == address(0)) {
            return address(this).balance;
        } else {
            return tokenAddress.balanceOf(address(this));
        }
    }

    /**
     * @dev Function to release tokens to OA beneficiary
     * @param tokenAddress token address, if address(0), native token else ERC20 token
     */
    function releaseTokens(IERC20 tokenAddress) external nonReentrant {
        if (msg.sender != geniContract.oaGrantor()) {
            revert ErrorNotAllowed();
        }
        address payable oaBeneficiary = payable(geniContract.oaBeneficiary());
        uint256 amount;
        if (address(tokenAddress) == address(0)) {
            amount = address(this).balance;
            (bool success, ) = oaBeneficiary.call{value: amount}("");
            if (!success) {
                revert ErrorReleaseTokens();
            }
        } else {
            amount = tokenAddress.balanceOf(address(this));
            tokenAddress.safeTransfer(oaBeneficiary, amount);
        }
        emit TokenTransferred(tokenAddress, msg.sender, amount);
    }
}

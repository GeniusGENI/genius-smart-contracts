// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract BenevolenceReceiver is ERC20, ReentrancyGuard {
    event BenevolenceReceived(
        address caller,
        address account,
        // the token amount / weight
        uint256 amount,
        uint256 weight,
        uint256 params
    );

    /**
     * @notice  we will allow any contract to mint onto this token.
     *          that will be pretty messy... in the real world, we should have
     *          a list of approved contracts that can migrate to this contract.
     */
    constructor() ERC20("Benevolence", "BEN") {}

    /**
     * @param account  beneficiary of this benevolence
     * @param amount   token amount
     * @param weight   weight, based on token amount
     * @param params   256-bit-packed parameters that can dynamically change
     *                 the functionality of 'benevolence'.
     */
    function benevolence(
        address account,
        uint256 amount,
        uint256 weight,
        uint256 params
    ) external nonReentrant {
        _mint(account, amount);
        emit BenevolenceReceived(
            msg.sender,
            account,
            settleCollateral,
            amount,
            weight,
            params
        );
    }
}

// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract BenevolenceReceiver is ERC20, ReentrancyGuard {
    struct GeniusMiner {
        // Slot 1 (256 bits)
        // if policy is True, then this miner goes by the rules of an Advanced
        // miner.
        bool policy;
        bool auctioned;
        bool exodus;
        uint16 startDay;
        uint16 promiseDays;
        // if > 0, then the shares were released and the "Late End Miner"
        // reward was claimed by the msg.sender on this Genius day.
        uint16 lemClaimDay;
        uint88 rewardShares;
        uint96 penaltyDelta;
        // Slot 2 (208 bits)
        // This cannot be transferred; likewise, it cannot enter the Auction
        // Pool.  Note: if the miner's index was greater than 255, then it
        // would not have been able to be sent to the Auction Pool.
        bool nonTransferable;
        //timestamp when miner been ended
        uint40 ended;
        uint64 principal;
        // if > 0, then this is a collateral miner that has a locked-in rate
        // to pay back Genius Debt.
        uint96 debtIssueRate;
    }

    struct GeniusMinerCache {
        bool policy;
        bool auctioned;
        bool exodus;
        bool nonTransferable;
        uint256 principal;
        uint256 promiseDays;
        uint256 rewardShares;
        uint256 startDay;
        uint256 lemClaimDay;
        uint256 penaltyDelta;
        uint256 debtIssueRate;
        uint256 ended;
    }

    event BenevolenceReceived(
            address caller,
            address account,
            address settleCollateral,
            uint256 tokenAmount,
            uint256 principalWeight
    );

    /**
     * @notice  we will allow any contract to mint onto this token.
     *          that will be pretty messy... in the real world, we should have
     *          a list of approved contracts that can migrate to this contract.
     */
    constructor() ERC20("Benevolence", "EXO") {}

    /**
     * @param account  beneficiary of this benevolence
     * @param settleCollateral  address of settlement collateral token
     * @param tokenAmount token amount
     * @param principalWeight weight, based on token amount
     *
     */
    function benevolence(
        address account,
        address settleCollateral,
        uint256 tokenAmount,
        uint256 principalWeight
    ) external nonReentrant {
        _mint(account, tokenAmount);
        emit BenevolenceReceived(
            msg.sender,
            account,
            settleCollateral,
            tokenAmount,
            principalWeight
        );
    }
}

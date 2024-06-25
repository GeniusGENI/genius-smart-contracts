// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";


contract ExodusReceiver is ERC20, ReentrancyGuard {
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
        uint16 rsPremiumDay;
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
        uint256 rsPremiumDay;
        uint256 penaltyDelta;
        uint256 debtIssueRate;
        uint256 ended;
    }

    event ExodusReceived(address indexed from_, address indexed beneficiary,
        uint256 amountGenitos, uint256 numMiners);

    /**
     * @notice  we will allow any contract to mint onto this token.
     *          that will be pretty messy... in the real world, we should have
     *          a list of approved contracts that can migrate to this contract.
     */
    constructor() ERC20("Exodus", "EXO"){}

    /**
     * @param beneficiary  beneficiary of this exodus
     * @param amountGenitos  the amount of Genitos that were burned.
     * @param miners array of all of the owner's (beneficiary's) miners
     *                 that were exodused, and thus, have exodus=true set.
     */
    function exodus(
        address beneficiary,
        uint256 amountGenitos,
        GeniusMiner[] calldata miners
    ) external nonReentrant {
        _mint(beneficiary, amountGenitos);
        for (uint256 i = 0; i < miners.length; i++) {
            _mint(beneficiary, miners[i].principal);
        }
        emit ExodusReceived(msg.sender, beneficiary, amountGenitos, miners.length);
    }
}

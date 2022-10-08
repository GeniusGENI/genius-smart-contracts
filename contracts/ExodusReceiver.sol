// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";


contract ExodusReceiver is ERC20, ReentrancyGuard {
    struct GeniusMiner {
        uint256 principal;
        uint256 promiseDays;
        uint256 rewardShares;
        uint256 startDay;
        uint256 lemClaimDay;
        uint256 penaltyDelta;
        uint256 debtIssueRate;
        bool policy;
        bool auctioned;
        bool exodus;
        bool ended;
        bool transferred;
    }

    event ExodusReceived(address indexed from_, address indexed beneficiary,
        uint256 amountGenitos, GeniusMiner[] miners);

    /**
     * @notice  we will allow any contract to mint onto this token.
     *          that will be pretty messy... in the real world, we should have
     *          a list of approved contracts that can migrate to this contract.
     */
    constructor() ERC20("Exodus", "EXO") {
        // TODO: what do we do if we do nothing? :)
    }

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
        emit ExodusReceived(msg.sender, beneficiary, amountGenitos, miners);
    }
}

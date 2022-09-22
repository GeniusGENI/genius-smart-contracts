// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "../Genius.sol";
contract GeniusMock is Genius {
    constructor(
        address _oaGrantor,
        address _oaBeneficiary,
        address _legacyGeni
    ) Genius(_oaGrantor, _oaBeneficiary, _legacyGeni) {
    }
    function mint(address owner, uint256 amount) public {
        _mint(owner, amount);
    }
    function dailyLateFeeForRSR(address minerAddress, uint256 minerId) public view returns (uint256) {
                // Require: Miner Ended is False
        Miner memory miner = minerStore[minerAddress][minerId];
        require(!miner.ended, "f");

        // Require: Miner LEM Claim Day == 0
        require(miner.lemClaimDay == 0, "L");

        uint256 promiseEndDay = miner.startDay + miner.promiseDays;
        uint256 cgd = _currentGeniusDay();

        // Require: CGD >= Promise End Day
        require(cgd >= promiseEndDay, "E");

        // Set the Miner LEM Claim Day to CGD
        minerStore[minerAddress][minerId].lemClaimDay = cgd;

        //(Simple / Adv) Shares -= Miner Reward Shares
        uint256 dailyLateFee;
        uint256 ceil;
        if (miner.policy) {
            calendar.decAdvShares(miner.rewardShares);
            // Need to consider PHI precision
            ceil = _ceiling(miner.principal * PHI_POW_2 / 7 / 100, PHI_PRECISION) / PHI_PRECISION;
        } else {
            calendar.decBasicShares(miner.rewardShares);
            // Need to consider PHI precision
            ceil = _ceiling(miner.principal * PHI / 7 / 100, PHI_PRECISION) / PHI_PRECISION;
        }

        // Calculate Daily Late Fee
        dailyLateFee = _min(miner.principal, ceil);

        return dailyLateFee;
    }
}

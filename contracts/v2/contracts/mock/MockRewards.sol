// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.23;

import "../Rewards.sol";

contract MockRewards is Rewards {
    constructor() Rewards() {
        // MockRewards constructor
    }

    function currentGeniusDayMock()
        external view returns(uint256)
    {
        return currentGeniusDay();
    }


    function canReleaseSharesMock(LibGenius.MinerStorage memory miner)
        external view returns(bool)
    {
        return _canReleaseShares(miner);
    }

    function canForceShutdownMock(address owner, LibGenius.MinerStorage memory miner)
        external view returns (bool)
    {
        return _canForceShutdown(owner, miner);
    }

    function logCapGrossRewardsMock(uint256 rewards) external pure returns(uint72 capped) {
        return _logCapGrossRewards(rewards);
    }
}

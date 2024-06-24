// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.23;

import "../Rewards.sol";

contract MockRewards is Rewards {
    constructor() Rewards() {
        // MockRewards constructor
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
}

# Data Structure

This should be further optimized in terms of integer size, and bit packing.

```rust
// Miner Storage
mapping(address => Miner[]) public minerStore;
// Miner Data Struct
struct Miner {
    uint256 principal;
    uint16 promiseDays;
    uint256 promiseEndDay;
    uint256 rewardShares;
    uint256 shareRate;
    uint256 startDay;
    uint256 lemRewardsClaimed;
    uint256 forceShutdownDay;
    uint256 minerEndDay;
    //for Policy below, 0 == simple, false (default) == simple
    uint256 policy;
    bool underAuction;
}

/**
    Mint Struct
    @notice This will eventually be a list of 9 Mint Summary data structures.
    */
Mint[] public mintStore;

struct Mint {
    uint256 periodStart;
    uint256 periodEnd;
    uint256 maxBurnableLegacy;
    uint256 bonusMultiplier;
    uint256 actualBurned;
    uint256 bonusLostForever;
}
```

class PackedNewGeniusMiner {
    constructor(token, amount, beneficiary, flags, promiseDays, unused1, coAccess, unused2) {
        this.token = token;
        this.amount = amount;
        this.beneficiary = beneficiary;
        this.flags = flags;
        this.promiseDays = promiseDays;
        this.unused1 = unused1;
        this.coAccess = coAccess;
        this.unused2 = unused2;
    }
}

class PackedGiftRedeem {
    constructor(owner, amount, shareRate) {
        this.owner = owner;         // Corresponds to the address type in Solidity
        this.amount = amount;       // Corresponds to the uint96 type in Solidity
        this.shareRate = shareRate; // Corresponds to the uint256 type in Solidity
    }
}

class MinerStorage {
    constructor(state, genius, promiseDays, share, startDay, eraStart, premiumStart) {
        this.state = state; // uint8 can be represented as a regular number
        this.genius = genius; // uint64 might need a big number library if values are large
        this.promiseDays = promiseDays; // uint16 can be represented as a regular number
        this.share = share; // uint88 might need a big number library if values are large
        this.startDay = startDay; // uint24 can be represented as a regular number
        this.eraStart = eraStart; // uint24 can be represented as a regular number
        this.premiumStart = premiumStart; // uint32 can be represented as a regular number
    }
}

class TodayStorage {
    // Initialize the class properties with default values
    constructor() {
        this.revenue = BigInt(0); // Using BigInt for uint128 to support large numbers
        this.premium = 0; // Assuming this fits within the safe integer range in JS
        this.daySummaries = 0;
        this._10daySummaries = 0;
        this._100daySummaries = 0;
        this._1000daySummaries = 0;
        this.unused = 0; // Placeholder for future use
    }
}

module.exports = { PackedNewGeniusMiner, PackedGiftRedeem, MinerStorage, TodayStorage };

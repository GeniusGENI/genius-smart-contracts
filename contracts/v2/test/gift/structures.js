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

module.exports = { PackedNewGeniusMiner, PackedGiftRedeem };

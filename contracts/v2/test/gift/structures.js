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

module.exports = { PackedNewGeniusMiner };

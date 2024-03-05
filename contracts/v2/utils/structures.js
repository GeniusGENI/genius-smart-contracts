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
    constructor(revenue, premium, daySummaries, _10daySummaries, _100daySummaries, _1000daySummaries, unused ) {
        this.revenue = revenue;
        this.premium = premium;
        this.daySummaries = daySummaries;
        this._10daySummaries = _10daySummaries;
        this._100daySummaries = _100daySummaries;
        this._1000daySummaries = _1000daySummaries;
        this.unused = unused;
    }
}


class ERC1618Supply {
    constructor(genius, mining, exiled) {
        this.genius = ethers.BigNumber.from(genius);
        this.mining = ethers.BigNumber.from(mining);
        this.exiled = ethers.BigNumber.from(exiled);
    }

    total() {
        return this.genius.add(this.mining).add(this.exiled);
    }
}

class MinerAuctionStorage {
    constructor(owner, minerKey, endingOn, unused, highestBidder, highestBid, totalBids) {
        this.owner = owner;
        this.minerKey = minerKey;
        this.endingOn = endingOn;
        this.unused = unused;
        this.highestBidder = highestBidder;
        this.highestBid = highestBid;
        this.totalBids = totalBids;
    }
}

class MinerCollateralAuctionStorage {
    constructor(highestBidder, highestBid, biddingFees, totalBids, endingOn, minerKey, owner, collateral) {
        this.highestBidder = highestBidder;
        this.highestBid = highestBid;
        this.biddingFees = biddingFees;
        this.totalBids = totalBids;
        this.endingOn = endingOn;
        this.minerKey = minerKey;
        this.owner = owner;
        this.collateral = collateral;
    }
}


class OwnerCappedDistGenius {
    constructor(owner, exile, treasury, revenue) {
        this.owner = owner;
        this.exile = exile;
        this.treasury = treasury;
        this.revenue = revenue;
    }

    total() {
        return this.owner.add(this.exile).add(this.treasury).add(this.revenue);
    }
}

class OwnerCappedDistCredit {
    constructor(owner, vault) {
        this.owner = owner; // number
        this.vault = vault;
    }

    total() {
        return this.owner.add(this.vault);
    }

}

class MinerAccountStorage {
    constructor(registeredUser, nextMinerKey, oldestMinerKey, minerCount, unused) {
        this.registeredUser = registeredUser;
        this.nextMinerKey = nextMinerKey;
        this.oldestMinerKey = oldestMinerKey;
        this.minerCount = minerCount;
        this.unused = unused;
    }
}

class PackedMintNft {
    constructor(chances, mode, weight, salt, unused = 0) {
        this.chances = chances;
        this.mode = mode;
        this.weight = weight;
        this.salt = salt;
        this.unused = unused;
    }
}



module.exports = { PackedNewGeniusMiner, PackedGiftRedeem, MinerStorage, TodayStorage, ERC1618Supply,
                   MinerAuctionStorage, OwnerCappedDistGenius, OwnerCappedDistCredit, MinerAccountStorage,
                   MinerCollateralAuctionStorage, PackedMintNft
                 };

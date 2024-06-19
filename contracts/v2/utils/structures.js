const { BigNumber } = require('ethers');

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

class MinerAccountStorage {
    constructor(registeredUser, nextMinerKey, oldestMinerKey, minerCount, unused) {
        this.registeredUser = registeredUser;
        this.nextMinerKey = nextMinerKey;
        this.oldestMinerKey = oldestMinerKey;
        this.minerCount = minerCount;
        this.unused = unused;
    }
}

class ShareSummary {
    constructor(advanced, advancedPending, basic, basicPending, basicMining) {
        this.advanced = advanced;
        this.advancedPending = advancedPending;
        this.basic = basic;
        this.basicPending = basicPending;
        this.basicMining = basicMining;
    }
}

class PackedCalendarEndMining {
    constructor(msgSender, lastDayServed, cgd, mintNft, unused = 0) {
        this.msgSender = msgSender;
        this.lastDayServed = lastDayServed;
        this.cgd = cgd;
        this.mintNft = mintNft;
        this.unused = unused;
    }
}

class MinerEnd {
    constructor({
        era = false,
        exodus = false,
        auction = false,
        guaranteed = false,
        policy = false,
        beneficiary = "0x0000000000000000000000000000000000000000",
        collateral = "0x0000000000000000000000000000000000000000",
        creditIssueRate = 0,
        startDay = 0,
        promiseDays = 0,
        genius = 0,
        premiumStart = 0,
        shares = 0,
        servedDays = 0,
        lemClaimAmount = 0,
        eraStart = 0,
        lastDayServed = 0
    } = {}) {
        this.era = era;
        this.exodus = exodus;
        this.auction = auction;
        this.guaranteed = guaranteed;
        this.policy = policy;
        this.beneficiary = beneficiary;
        this.collateral = collateral;
        this.creditIssueRate = creditIssueRate;
        this.startDay = startDay;
        this.promiseDays = promiseDays;
        this.genius = genius;
        this.premiumStart = premiumStart;
        this.shares = shares;
        this.servedDays = servedDays;
        this.lemClaimAmount = lemClaimAmount;
        this.eraStart = eraStart;
        this.lastDayServed = lastDayServed;
    }
}

/**
 * Represents a summarized state for a specific calendar period, packing various metrics.
 */
class PackedCalendarSummarize {
    /**
     * Constructs an instance of PackedCalendarSummarize with initial values.
     *
     * @param {boolean} mintNft - Indicates if NFT minting is enabled for the period.
     * @param {string} summarizer - Address of the summarizer.
     * @param {number} miningSupply - The total mining supply for the period.
     * @param {number} maxWork - The maximum work (days) allowed for the period.
     * @param {number} period - The period being summarized.
     * @param {number} reserveSupply - The total reserve supply for the period.
     */
    constructor(mintNft, summarizer, miningSupply, maxWork, period, reserveSupply) {
        this.mintNft = mintNft;
        this.summarizer = summarizer;
        this.miningSupply = miningSupply;
        this.maxWork = maxWork;
        this.period = period;
        this.reserveSupply = reserveSupply;
    }
}

class PerformanceStorage {
    constructor(advanced=0, basic=0) {
        this.advanced = BigNumber.from(advanced);
        this.basic = BigNumber.from(basic);
    }
}

class PackedTotalPps {
    constructor(startDay, lastDayServed, policy) {
        this.startDay = startDay;
        this.lastDayServed = lastDayServed;
        this.policy = policy;
    }
}

class CalendarResults {
    constructor(minted, shareRateInc, numPeriods, premiumLevel) {
        this.minted = minted;
        this.shareRateInc = shareRateInc;
        this.numPeriods = numPeriods;
        this.premiumLevel = premiumLevel;
    }
}

class PpsCalculationParams {
    constructor(policy = 0, dayIndex = 0, minted = 0, revenue = 0, advShares = 0, basicShares = 0) {
        this.policy = policy;
        this.dayIndex = dayIndex;
        this.minted = minted;
        this.revenue = revenue;
        this.advShares = advShares;
        this.basicShares = basicShares;
    }
}


class ValidatedNumbers {
    _validateInput(input, max, name) {
        if (input.lt(0) || input.gt(max)) {
            throw new Error(`${name} (${input}) must be a number between 0 and ${max}`);
        }
        return input;
    }

    _formatNumber(num) {
        return num.toLocaleString('en-US', { maximumFractionDigits: 0 });
    }
}

class AdvShareStorage extends ValidatedNumbers {
    constructor(amount, pending, rate) {
        super();
        this.amount = this._validateInput(BigNumber.from(amount), BigNumber.from(2).pow(96).sub(1), 'amount');
        this.pending = this._validateInput(BigNumber.from(pending), BigNumber.from(2).pow(96).sub(1), 'pending');
        this.rate = this._validateInput(BigNumber.from(rate), BigNumber.from(2).pow(64).sub(1), 'rate');
    }
}

class BasicShareStorage extends ValidatedNumbers {
    constructor(amount, pending, mining) {
        super();
        this.amount = this._validateInput(BigNumber.from(amount), BigNumber.from(2).pow(88).sub(1), 'amount');
        this.pending = this._validateInput(BigNumber.from(pending), BigNumber.from(2).pow(80).sub(1), 'pending');
        this.mining = this._validateInput(BigNumber.from(mining), BigNumber.from(2).pow(88).sub(1), 'mining');
    }
}



class RewardSummary {
    constructor(rewards, premium, geniusPremium, rewardsPremium, premiumLevel) {
        // Assuming the values are capped at uint88, we will ensure they don't exceed the limit
        const MAX_UINT88 = BigInt("0xFFFFFFFFFFFFFFFFFFFF"); // Equivalent to 2^88 - 1

        this.rewards = BigInt(rewards);
        this.premium = BigInt(premium);
        this.geniusPremium = BigInt(geniusPremium);
        this.rewardsPremium = BigInt(rewardsPremium);
        this.premiumLevel = BigInt(premiumLevel);

        if (this.rewards > MAX_UINT88 || this.premium > MAX_UINT88 || this.geniusPremium > MAX_UINT88 || this.rewardsPremium > MAX_UINT88 || this.premiumLevel > MAX_UINT88) {
            throw new Error("Value exceeds uint88 limit");
        }
    }
}

module.exports = { PackedNewGeniusMiner, PackedGiftRedeem, MinerStorage, TodayStorage, ERC1618Supply,
                   MinerAuctionStorage, OwnerCappedDistGenius, MinerAccountStorage, ShareSummary,
                   PackedCalendarEndMining, MinerEnd, PackedCalendarSummarize, PerformanceStorage,
                   PackedTotalPps, CalendarResults, PpsCalculationParams, AdvShareStorage,
                   BasicShareStorage, RewardSummary
                 };

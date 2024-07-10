const {BigNumber} = require('ethers');
const { PHI_PRECISION, PHI_NPOW_1, PHI_NPOW_3, PHI_NPOW_4, PHI_NPOW_5,
        PHI_NPOW_6 }
        = require("./constants.js");
const { expect } = require("chai");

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
  constructor(state = 0, genius = BigNumber.from(0), promiseDays = 0, share = BigNumber.from(0), startDay = 0, eraStart = 0, premiumStart = 0) {
    this.state = state; // uint8 can be represented as a regular number
    this.genius = BigNumber.from(genius); // uint64, using BigNumber for large values
    this.promiseDays = promiseDays; // uint16 can be represented as a regular number
    this.share = BigNumber.from(share); // uint88, using BigNumber for large values
    this.startDay = startDay; // uint24 can be represented as a regular number
    this.eraStart = eraStart; // uint24 can be represented as a regular number
    this.premiumStart = premiumStart; // uint32 can be represented as a regular number
  }
}

class TodayStorage {
  // Initialize the class properties with default values
  constructor(revenue, premium, daySummaries, _10daySummaries, _100daySummaries, _1000daySummaries, unused) {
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
    this.genius = BigNumber.from(genius);
    this.mining = BigNumber.from(mining);
    this.exiled = BigNumber.from(exiled);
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

// TODO -- consider using assertValues() in constructor for this and similar
class OwnerCappedDistGenius {
  constructor(owner = "0", exile = "0", treasury = "0", revenue = "0") {
    this.owner = BigNumber.from(owner);
    this.exile = BigNumber.from(exile);
    this.treasury = BigNumber.from(treasury);
    this.revenue = BigNumber.from(revenue);
  }

  static fromObject(obj) {
    return new OwnerCappedDistGenius(obj.owner, obj.exile, obj.treasury, obj.revenue);
  }

  total() {
    return this.owner.add(this.exile).add(this.treasury).add(this.revenue);
  }

  updateFromTotal(amount) {
    const expectedOwner = amount.mul(PHI_NPOW_2).div(PHI_PRECISION);
    const expectedExile = amount.mul(PHI_NPOW_2).div(PHI_PRECISION);
    const expectedTreasury = amount.mul(PHI_NPOW_4).div(PHI_PRECISION);
    const expectedRevenue = amount.mul(PHI_NPOW_5).div(PHI_PRECISION);

    this.owner = expectedOwner;
    this.exile = expectedExile;
    this.treasury = expectedTreasury;
    this.revenue = expectedRevenue;
  }

  assertValues() {
    const amount = this.total();

    const expectedOwner = amount.mul(PHI_NPOW_2).div(PHI_PRECISION);
    const expectedExile = amount.mul(PHI_NPOW_2).div(PHI_PRECISION);
    const expectedTreasury = amount.mul(PHI_NPOW_4).div(PHI_PRECISION);
    const expectedRevenue = amount.mul(PHI_NPOW_5).div(PHI_PRECISION);

    expect(this.owner).to.equal(expectedOwner,
        "Owner amount is incorrect");
    expect(this.exile).to.equal(expectedExile,
        "Exile amount is incorrect");
    expect(this.treasury).to.equal(expectedTreasury,
        "Treasury amount is incorrect");
    expect(this.revenue).to.equal(expectedRevenue,
        "Revenue amount is incorrect");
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
  constructor(advanced = 0, basic = 0) {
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

/**
 * Class to manage and encode the state of various miner flags into a 16-bit integer.
 * Each flag corresponds to a specific bit in the 16-bit integer, allowing compact
 * storage of multiple boolean flags in a single number.
 *
 * Flags are distributed as follows:
 * - Bits 0-7: General miner state flags
 * - Bits 8-15: Share-related flags, with specific bits (9, 10) unused in current configuration
 *
 * @property {boolean} era - Flag for the miner state era.
 * @property {boolean} exodus - Flag marking the exodus state.
 * @property {boolean} reserved - Flag to allow access to reserved data.
 * @property {boolean} lemClaim - Flag related to LEM claims.
 * @property {boolean} noTx - Flag marking "do not transfer".
 * @property {boolean} ruAccess - Flag to allow Registered User access.
 * @property {boolean} auction - Flag related to auctions.
 * @property {boolean} guaranteed - Flag marking guaranteed state.
 * @property {boolean} mintNft - Flag for minting NFT.
 * @property {boolean} beneficiary - Flag for beneficiary conditions.
 * @property {boolean} coAccess - Flag for co-owner access.
 * @property {boolean} released - Flag marking the release state.
 * @property {boolean} credit - Flag marking credit acquisition.
 * @property {boolean} policy - Flag marking policy state.
 */
class MinerFlags {
  constructor(flags = 0) {
    this.era = !!(flags & (1 << 0));
    this.exodus = !!(flags & (1 << 1));
    this.reserved = !!(flags & (1 << 2));
    this.lemClaim = !!(flags & (1 << 3));
    this.noTx = !!(flags & (1 << 4));
    this.ruAccess = !!(flags & (1 << 5));
    this.auction = !!(flags & (1 << 6));
    this.guaranteed = !!(flags & (1 << 7));
    this.mintNft = !!(flags & (1 << 8));
    this.beneficiary = !!(flags & (1 << 11));
    this.coAccess = !!(flags & (1 << 12));
    this.released = !!(flags & (1 << 13));
    this.credit = !!(flags & (1 << 14));
    this.policy = !!(flags & (1 << 15));
  }

  /**
   * Encodes the state of each flag into a single 16-bit integer. This method
   * applies bit manipulation to set the appropriate bits based on the boolean
   * states of each flag property.
   *
   * @returns {number} Encoded 16-bit integer representing all flags.
   */
  encodeFlags() {
    let flags = 0;
    if (this.era) flags |= (1 << 0);
    if (this.exodus) flags |= (1 << 1);
    if (this.reserved) flags |= (1 << 2);
    if (this.lemClaim) flags |= (1 << 3);
    if (this.noTx) flags |= (1 << 4);
    if (this.ruAccess) flags |= (1 << 5);
    if (this.auction) flags |= (1 << 6);
    if (this.guaranteed) flags |= (1 << 7);
    if (this.mintNft) flags |= (1 << 8);
    if (this.beneficiary) flags |= (1 << 11);
    if (this.coAccess) flags |= (1 << 12);
    if (this.released) flags |= (1 << 13);
    if (this.credit) flags |= (1 << 14);
    if (this.policy) flags |= (1 << 15);

    return flags;
  }

  /**
   * Prints all the flags that are set to true.
   */
  printTrueFlags() {
    console.log(`miner flags with value ${this.encodeFlags()} has these flags set:`);
    console.log("####################");
    for (const [key, value] of Object.entries(this)) {
      if (value === true) {
        console.log(`${key}`);
      }
    }
    console.log("####################");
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


class OwnerCappedDistCredit {
  constructor(owner, vault) {
    this.owner = owner; // number
    this.vault = vault;
  }

  total() {
    return this.owner.add(this.vault);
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

class MinerCredit {
  constructor(collateral = '0x0000000000000000000000000000000000000000', creditIssueRate = 0) {
    this.collateral = collateral;
    this.creditIssueRate = creditIssueRate;
  }
}

class MinerReservedStorage {
  /**
   * @param {number} lemClaimDay - The day the LEM claim was made.
   * @param {string} reserved - Data reserved for future use.
   */
  constructor(lemClaimDay = 0, reserved = BigNumber.from(0)) {
    this.lemClaimDay = lemClaimDay;
    this.reserved = reserved;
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
    return num.toLocaleString('en-US', {maximumFractionDigits: 0});
  }
}

class AdvShareStorage extends ValidatedNumbers {
  constructor(amount = 0, pending = 0, rate = 0) {
    super();
    this.amount = this._validateInput(BigNumber.from(amount), BigNumber.from(2).pow(96).sub(1), 'amount');
    this.pending = this._validateInput(BigNumber.from(pending), BigNumber.from(2).pow(96).sub(1), 'pending');
    this.rate = this._validateInput(BigNumber.from(rate), BigNumber.from(2).pow(64).sub(1), 'rate');
  }
}

class BasicShareStorage extends ValidatedNumbers {
  constructor(amount = 0, pending = 0, mining = 0) {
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

class EditionStorage {
    constructor(startTime = 0, reserved = 0) {
        this.startTime = startTime;
        this.reserved = BigNumber.from(reserved);
    }
}

class ClaimStorage {
    constructor(
        readyBlock = 0,
        chances = 0,
        weight = 0,
        salt = 0
    ) {
        this.readyBlock = readyBlock;
        this.chances = BigNumber.from(chances);
        this.weight = weight;
        this.salt = salt;
    }
}

class DayShare {
    constructor(day = 0, shareRate = 0, unused = 0) {
        this.day = day;
        this.shareRate = BigNumber.from(shareRate);
        this.unused = BigNumber.from(unused);
    }
}

class ExtraRevenueDist {
    constructor(revenue = "0", exile = "0", treasury = "0") {
        this.revenue = BigNumber.from(revenue);
        this.exile = BigNumber.from(exile);
        this.treasury = BigNumber.from(treasury);
    }

    static fromObject(obj) {
        return new ExtraRevenueDist(obj.revenue, obj.exile, obj.treasury);
    }

    total() {
        return this.revenue.add(this.exile).add(this.treasury);
    }

    updateFromTotal(amount) {
        amount = BigNumber.from(amount);
        const expectedTreasury = amount.mul(PHI_NPOW_4).div(PHI_PRECISION);
        const expectedExile = amount.mul(PHI_NPOW_3).div(PHI_PRECISION);
        const expectedRevenue = amount.sub(expectedTreasury).sub(expectedExile);

        this.treasury = expectedTreasury;
        this.exile = expectedExile;
        this.revenue = expectedRevenue;
    }

    assertValues() {
        const amount = this.total();

        const expectedTreasury = amount.mul(PHI_NPOW_4).div(PHI_PRECISION);
        const expectedExile = amount.mul(PHI_NPOW_3).div(PHI_PRECISION);
        const expectedRevenue = amount.sub(expectedTreasury).sub(expectedExile);

        expect(this.treasury).to.equal(expectedTreasury, "Treasury amount is incorrect");
        expect(this.exile).to.equal(expectedExile, "Exile amount is incorrect");
        expect(this.revenue).to.equal(expectedRevenue, "Revenue amount is incorrect");
    }
}

class RewardsDist {
    constructor(reward = "0", revenue = "0", exile = "0", treasury = "0") {
        this.reward = BigNumber.from(reward);
        this.revenue = BigNumber.from(revenue);
        this.exile = BigNumber.from(exile);
        this.treasury = BigNumber.from(treasury);
    }

    static fromObject(obj) {
        return new RewardsDist(obj.reward, obj.revenue, obj.exile, obj.treasury);
    }

    total() {
        return this.reward.add(this.revenue).add(this.exile).add(this.treasury);
    }

    updateFromTotal(amount) {
        amount = BigNumber.from(amount);

        const expectedTreasury = amount.mul(PHI_NPOW_6).div(PHI_PRECISION);
        const expectedExile = amount.mul(PHI_NPOW_5).div(PHI_PRECISION);
        const expectedRevenue = amount.mul(PHI_NPOW_3).div(PHI_PRECISION);
        const expectedReward = amount.sub(expectedTreasury).sub(expectedExile).sub(expectedRevenue);

        this.treasury = expectedTreasury;
        this.exile = expectedExile;
        this.revenue = expectedRevenue;
        this.reward = expectedReward;
    }

    assertValues() {
        const amount = this.total();

        const expectedTreasury = amount.mul(PHI_NPOW_6).div(PHI_PRECISION);
        const expectedExile = amount.mul(PHI_NPOW_5).div(PHI_PRECISION);
        const expectedRevenue = amount.mul(PHI_NPOW_3).div(PHI_PRECISION);
        const expectedReward = amount.sub(expectedTreasury).sub(expectedExile)
            .sub(expectedRevenue);

        expect(this.treasury).to.equal(expectedTreasury,
            "Treasury amount is incorrect");
        expect(this.exile).to.equal(expectedExile,
            "Exile amount is incorrect");
        expect(this.revenue).to.equal(expectedRevenue,
            "Revenue amount is incorrect");
        expect(this.reward).to.equal(expectedReward,
            "Reward amount is incorrect");
    }
}

class OwnerRewardsDist {
  constructor(beneficiary = "0", exile = "0", revenue = "0") {
    this.beneficiary = BigNumber.from(beneficiary);
    this.exile = BigNumber.from(exile);
    this.revenue = BigNumber.from(revenue);
  }

  static fromObject(obj) {
    return new OwnerRewardsDist(obj.beneficiary, obj.exile, obj.revenue);
  }

  total() {
    return this.beneficiary.add(this.exile).add(this.revenue);
  }

  updateFromTotal(amount) {
    const expectedBeneficiary = amount.mul(PHI_NPOW_1).div(PHI_PRECISION);
    const expectedExile = amount.mul(PHI_NPOW_3).div(PHI_PRECISION);
    const expectedRevenue = amount.mul(PHI_NPOW_4).div(PHI_PRECISION);

    this.beneficiary = expectedBeneficiary;
    this.exile = expectedExile;
    this.revenue = expectedRevenue;
  }

  assertValues() {
    const amount = this.total();

    const expectedBeneficiary = amount.mul(PHI_NPOW_1).div(PHI_PRECISION);
    const expectedExile = amount.mul(PHI_NPOW_3).div(PHI_PRECISION);
    const expectedRevenue = amount.mul(PHI_NPOW_4).div(PHI_PRECISION);

    expect(this.beneficiary).to.equal(expectedBeneficiary,
        "Beneficiary amount is incorrect");
    expect(this.exile).to.equal(expectedExile,
        "Exile amount is incorrect");
    expect(this.revenue).to.equal(expectedRevenue,
        "Revenue amount is incorrect");
  }
}


module.exports = {
  PackedNewGeniusMiner,
  PackedGiftRedeem,
  MinerStorage,
  TodayStorage,
  ERC1618Supply,
  MinerAuctionStorage,
  OwnerCappedDistGenius,
  MinerAccountStorage,
  ShareSummary,
  PackedCalendarEndMining,
  MinerEnd,
  PackedCalendarSummarize,
  PerformanceStorage,
  PackedTotalPps,
  CalendarResults,
  MinerFlags,
  PackedMintNft,
  OwnerCappedDistCredit,
  MinerCollateralAuctionStorage,
  MinerCredit,
  MinerReservedStorage,
  ValidatedNumbers,
  AdvShareStorage,
  BasicShareStorage,
  RewardSummary,
  PpsCalculationParams,
  EditionStorage,
  ClaimStorage,
  DayShare,
  ExtraRevenueDist,
  RewardsDist
};

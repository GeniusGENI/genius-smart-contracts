// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;

/*******************************************************************************
 *
 *
 * ERROR CODES
 *
 *
 ******************************************************************************/

// General (all contracts)
error EUnauthorized();
error ERequiresGrantor();

// Calendar Calculations
error EMustSummarizeDays();

// TODO: are these used?  check!
error EConstructorParams();
error ENullGenius();
error EInvalidGenius();


/*******************************************************************************
 *
 *
 * GENIUS FINANCIAL SMART CONTRACT INTERFACES
 *
 * Only put interfaces here if there's a reason to not show the interface data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

interface IGeniusPublic {
    // Genius Standard
    function PHI() external view returns(uint256);

    // ERC-20 Standard
    function transferFrom(address sender, address recipient, uint256 amount)
        external returns(bool);
    function transfer(address recipient, uint256 amount) external returns(bool);
    function permit(address owner, address spender, uint256 value,
        uint256 deadline, uint8 v, bytes32 r, bytes32 s) external;

    // Genius Implementation
// TODO: rename this -- oaGrantor will become grantor()
    function oaGrantor() external returns(address);
    function grantor() external returns(address);

// TODO: rename this -- oaBeneficiary will become treasury()
    function oaBeneficiary() external returns(address);
    function treasury() external returns(address);
}

interface ICalendarPublic {
    // TODO: suggest renaming to "last summarized Genius day" or something
    // or "latestGeniusDaySummary", or "latestGeniusSummary", where it's a struct or something.
    // Because remember: all of those globals for the "latest summarized periods" can be packed
    // into a single slot.
    function geniusDay() external returns(uint256);
}

/*******************************************************************************
 *
 *
 * CONSTANTS
 *
 *
 ******************************************************************************/

uint256 constant GENIUS_LAUNCH_TIME = 1670964246;
uint256 constant GENIUS_DECIMALS = 9;
// Merkle Root for all sacrifice participants and their claimable amount of GENI
bytes32 constant MERKLE_ROOT = 0xcad71776a60b1a4ca80bfa5452bfc50beeb645b7f64e97f5c464ef45a41d548d;

/**
 * @dev System math number precisions
 */
uint256 constant GENIUS_PRECISION = 10**9;
uint256 constant PHI_PRECISION = 10**27;
uint256 constant SHARE_PRECISION = 10**18;
uint256 constant PREMIUM_PRECISION = 10**12;

/**
 * @dev PHI ratio numbers
 *
 * Naming guidelines:
 *      - POW means "to the power of"
 *      - NPOW means "to the negative power of"
 */

uint256 constant PHI = 1618033988749894848204586834;
uint256 constant PHI_POW_PHI = 2178457567937599147372545702;
uint256 constant PHI_POW_2 = 2618033988749894848204586834;

uint256 constant PHI_NPOW_2 = 381966011250105151795413165;
uint256 constant PHI_NPOW_3 = 236067977499789696409173668;
uint256 constant PHI_NPOW_35 = 185585165755868070296169165;



/*******************************************************************************
 *
 *
 * GENIUS CONTRACTS
 *
 *
 ******************************************************************************/

// TODO: only use this for the LEGACY_GENI contract address
address constant GENIUS_LEGACY_CONTRACT = 0xAAC1abdb4fB7a91a0e2E036dFacC45F708ed6a39;
//address constant GENIUS_NFT_CONTROLLER_CONTRACT = address(0);
//address constant GENIUS_AUCTION_CONTRACT = address(0);
address constant GENIUS_CALENDAR_CONTRACT = address(0);
//address constant GENIUS_COLLATERAL_AUCTION_CONTRACT = address(0);
//address constant GENIUS_COLLATERAL_VAULT_CONTRACT = address(0);
address constant GENIUS_TOKEN_CONTRACT = address(0);
//// NOTE: the Hexodus contract may be upgraded!  it may just fizzle
//address constant GENIUS_HEXODUS_CONTRACT = address(0);
address constant GENIUS_MINERS_CONTRACT = address(0);
//address constant GENIUS_PREMIUM_CONTRACT = address(0);
//address constant GENIUS_REWARD_COLLECTION_CONTRACT = address(0);

// TODO: this will be set to the Migration contract -- remove this TODO before
// publicizing this Genius Library source code.
address constant GENIUS_EXODUS_CONTRACT = address(0);

// TODO: remove if we don't use this.  i'm sure we will tho...
//interface IMiners { }

/*******************************************************************************
 *
 *
 * GENIUS LIBRARY IMPLEMENTATION
 *
 *
 ******************************************************************************/

library GeniusLib {
    /***************************************************************************
     *
     *
     * Event Logging
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * Data Structures
     *
     *
     **************************************************************************/

    // TODO: put all errors within here. -- it won't cost more gas versus removing "library GeniusLib", right? =X
    // TODO: All constants within here. -- as long as it doesn't cost more gas versus removing "library" declaration.

    // Fundamental data for Miners created by the existing Dapp UI.  This data will
    // not help developers become aware of more complicated states for the Genius
    // Miner, because the Transfer Flags only communicate whether or not the Miner
    // can be transferred to another account.
    //
    // TODO: consider calling this a name that lets you know it is the "smaller"
    // Miner data set.  "Simple"?  "Simplified"?
    struct LegacyMiner {
        bool policy;
        bool auctioned;
        bool exodus;
        uint256 startDay;
        uint256 promiseDays;
        // The day that a Late End Mining reward was claimed from the Miner's Genius
        uint256 lemClaimDay;
        uint256 rewardShares;
        uint256 premiumStart;
        // Although this is uint8 within storage, ultimately in memory it is treated
        // as the boolean data type because any flag set renders the Miner unable to
        // be transferred, resulting in a value greater than 0.  Therefore, boolean
        // is used for the data in memory.
        bool nonTransferable;
        uint256 ended;
        // The original amount of Genius used to create the Miner
        uint256 genius;
        uint256 creditIssueRate;
    }

    // A complete representation of the Miner's fundamental data
    struct Miner {
        // 8 bits of encoded data to describe the Miner's most current condition
        // TODO: is it better to leave this out?  keep it as a struct?  or keep the
        // data as 256 bits?
        MinerState state;
        // The original amount of Genius used to create the Miner
        uint256 genius;
        uint256 promiseDays;
        // 8 bits of encoded data for the Miner's share of the Genius economy
        // TODO: is it better to leave this out?  keep it as a struct?  or keep the
        // data as 256 bits?  Or separate the "shares" and the data struct?
        // or even just have a separate MinerShareFlags struct and 'rewardShares'
        // data will be uint256?  This will be more compatible with Genius's code...
        MinerShare share;
        uint256 startDay;
        // The first day that the Miner begins collecting revenue.  This value
        // defaults to the startDay if it is set to zero.
        uint256 collectStart;
        // The market premium for Early End Mining at the time the Miner was created
        uint256 premiumStart;

        // Extra information
        //
        // TODO: only populate this information if a function asks for it... because
        // we don't always need to do all of these extra reads just to get this info
        MinerReserved reserved;
        MinerCredit credit;
    }

    // The MinerStorage State data converted to descriptive flags.  This only exists
    // in memory, hence it does not follow the "Storage" convention.  "Cache" isn't
    // used because Genius naming always implies that the structure is to be used in
    // the EVM memory when "Storage" is not specified at the end of the name.
    struct MinerState {
        bool collecting;
        bool exodus;
        bool allowReserve;
        bool lemClaimed;
        // This is currently unused in storage by the Genius contract ecosystem.
        // This may also be removed from this memory data structure in the future
        // before officially publishing this Genius Library.
        bool nonTransferable;
        // The Account's Registered User (RU) has access to transfer the Miner under
        // its own exclusive control.
        bool ruAccess;
        bool auction;
        // The Miner's user guarantees that the Miner will fulfill serving all of
        // the Genius days that it promised to serve.  Therefore, this flag signals
        // for the Genius contract to lock-in that promise.
        bool guaranteed;
    }

    struct MinerShare {
        // The maximum value is 82 bits
        uint256 amount;
        // TODO: the first flag is not used in storage.  Should remove this.
        bool reserved;
        // The rewards are paid to a beneficiary and not the Miner's primary owner.
        bool beneficiary;
        // This Miner has a specified account with "co-ownership" that allows the
        // account to transfer the Miner under its own exclusive control.
        bool coAccess;
        // The Miner's shares are no-longer accounted for by the Genius contracts.
        bool released;
        // The shares were assigned via Genius Credit.
        bool credit;
        // If true, this Miner uses the Advanced Policy.
        bool policy;
    }

    struct MinerReserved {
        // Maximum value is 24 bits
        uint256 lemClaimDay;
        // Data bits for the Miner's reserved data.  The actual reserved data spans
        // only 232 bits.
        uint256 reserved;
    }

    struct MinerCredit {
        // The collateral's token contract address
        address collateral;
        // Maximum value of 96 bits
        uint256 creditIssueRate;
    }

    struct MinerAccount {
        address registeredUser;
        uint256 nextMinerKey;
        uint256 reserved;
    }

    // The entirety of Genius Credit accounting.  The `issued` and `settled`
    // values here are the sum of all Collateral Credits.
    struct TotalCredit {
        // Maximum size is 88 bits
        uint256 issued;
        uint256 settled;
        // 40-bit time stamps for when Credit Issuance automatically paused,
        // due to system credit limitations, or automatically resumed.
        uint256 autoPause;
        uint256 autoResume;
    }

    struct CollateralCredit {
        // The amount of Genius credit issued by this collateral token.  Max
        // value size is 88 bits.
        uint256 issued;
        // The amount of Genius credit settled for this collateral token.  The
        // maximum value size is also 88 bits.
        uint256 settled;

        // This is a valid collateral record, indicating that a collateral
        // mapping exists.
        bool exists;

        // The Collateral Vault is actively accepting collateral deposits to
        // issue Genius credit.
        bool active;

        // The latest issue bid rate.  This is stored as the reciprocal.  Max
        // value is 96 bits.
        uint256 issueRate;
        // A 40-bit time stamp of the last time Genius credit was issued from
        // a deposit of this collateral.
        uint256 lastIssuance;
        // The refund amount in Native Tokens.  The maximum value is 128 bits.
        uint256 refunds;
        // Reserved for future contracts.  Max value of 56 bits.
        uint256 reserved;
    }

    /***************************************************************************
     *
     *
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * GRANTOR FUNCTIONALITY
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * FUNCTIONS -- These are important functions when working with Genius
     * contracts.
     *
     *
     **************************************************************************/

    /**
     * @dev cheap way to check if a contract should be in the Genius ecosystem
     */
    function checkForGenius(address _contractToCheck) external view {
        if (_contractToCheck == address(0)) {
            revert ENullGenius();
        }

        try IGeniusPublic(_contractToCheck).PHI() returns(uint256 phi) {
            if (phi == 0) {
                revert EInvalidGenius();
            }
        }
        catch {
            revert EInvalidGenius();
        }
    }

    /**
     * @dev calculates the Current Genius Day
     */
    function currentGeniusDay() external view returns(uint256) {
        unchecked {
            return (block.timestamp - GENIUS_LAUNCH_TIME) / 1 days;
        }
    }
}

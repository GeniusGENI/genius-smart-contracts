// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2023. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./GeniusLib.sol";
import "./GeniusCore.sol";

/*******************************************************************************
 *
 * CollateralAuction
 *
 * Genius collateral auction contract
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE ERRORS SPECIFIC TO THIS CONTRACT
 *
 * Only put errors here if there is a reason to not show these errors to the
 * public, such as Migration errors or errors that specifically refer to Genius
 * "version 1" or "version 2".  Genius v1 errors will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE INTERFACES SPECIFIC TO THIS CONTRACT
 *
 * Only put interfaces here if there's a reason to not show the interface data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

interface ICollateralVaultCollateralAuctionAccess {
    function existingCollaterals(address collateral) external returns (bool);
    function activeCollaterals(address collateral) external returns (bool);
    function price() external returns(uint256);
}

/*******************************************************************************
 *
 * PRIVATE CONSTANTS SPECIFIC TO THIS CONTRACT
 *
 * Only put constants here if there's a reason to not show the constant data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

//TODO update ICollateralVault with necessary functions
contract CollateralAuction is GeniusCore {

    constructor() {
        //TODO check interfaces for updated
        GeniusLib.checkForGenius(GENIUS_TOKEN_CONTRACT);
        GeniusLib.checkForGenius(GENIUS_MINERS_CONTRACT);
        GeniusLib.checkForGenius(GENIUS_CALENDAR_CONTRACT);
        GeniusLib.checkForGenius(GENIUS_COLLATERAL_VAULT_CONTRACT);

        // Set version 2 contracts
        v2genius = IGeniusPublic(GENIUS_TOKEN_CONTRACT);
        v2miners = IMinersPublic(GENIUS_MINERS_CONTRACT);
        v2calendar = ICalendarPublic(GENIUS_CALENDAR_CONTRACT);
        v2collateralVault = ICollateralVaultCollateralAuctionAccess(GENIUS_COLLATERAL_VAULT_CONTRACT);
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     * 
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.

    IGeniusPublic internal immutable v2genius;
    IMiners internal immutable v2miners;
    ICalendarPublic internal immutable v2calendar;
    ICollateralVault internal immutable v2collateralVault;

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

    event MinerCollateralAuctionOffered(
        address collateral,
        address powner,
        uint24 minerKey
    );

    event MinerCollateralAuctionCancel(
        address collateral,
        address powner,
        uint24 minerKey
    );

    event CollateralAuctionFirstBid(
        address indexed collateral,
        address indexed powner,
        uint24 minerKey,
        address indexed bidder,
        uint104 amount,
        uint40 expiration
    );

    event CollateralAuctionBid(
        address indexed collateral,
        address indexed powner,
        uint24 minerKey,
        address priorBidder,
        address indexed bidder,
        uint104 amount,
        uint40 newExpiration
    );

    event MinerCollateralAuctionTransfer(
        address indexed collateral,
        address indexed powner,
        uint24 minerKey,
        address indexed newOwner,
        uint24 newMinerKey,
        uint104 winningBid,
        uint104 pownerTokens,
        uint104 extraRevenue
    );

    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/

    struct CollateralAuctionStorage {
        address owner;
        uint24 minerKey;
        uint24 totalBids;
        uint40 end;
        uint8 overage;
        address collateral;
        uint96 highestBid;
        address highestBidder;
        uint96 reserved;
    }

    /***************************************************************************
     *
     * LEGACY
     * GENIUS V1 STATE DATA
     * --> These will all be deprecated
     *
     * TODO: delete this line after reading this: if there is no Genius v1 state
     * data, such as with brand new contracts or Genius v2-only contracts, then
     * this comment block is useless and should be removed entirely.
     *
     * The purpose of this coding section is to help with converting the Genius v1
     * contract to a Genius v2 contract.  We should organize the code so that we are
     * completely aware of which state data will *only* remain as Genius v1.  Once
     * we are done with the contract, all state variables under this section can be
     * removed to lessen the contract byte size.
     *
     **************************************************************************/

    /***************************************************************************
     *
     * PUBLIC ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    // Genius v1

    // Genius v2

    /***************************************************************************
     *
     * INTERNAL ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    // Genius v1

    // Genius v2
    mapping(address => uint256[]) internal _collateralAuctionUserStore;
    CollateralAuctionStorage[] internal _collateralAuctionPool;

    /***************************************************************************
     *
     * PRIVATE STATE DATA -- Abstract Contracts ONLY!!!
     *
     * For abstract contracts, the private members will be within their very own
     * section.  If this contract is not abstract, do not implement private
     * members, and remove this comment block!
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * Cache Data Structs
     *
     *
     **************************************************************************/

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
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    //TODO calldata uint24 minerKey + address collateral (single word)?
    function startCollateralAuction(uint256 minerKey, address collateral) external {
        //TODO check CV for 'active' collateral status
        if(!v2collateralVault.existingCollaterals(collateral)) revert GeniusLib.EInvalidCollateral();

        GeniusLib.Miner memory miner = 

        uint256 auctionId = _collateralAuctionPool.length;
        _collateralAuctionPool[auctionId] = CollateralAuctionStorage({
            owner: msg.sender,
            minerKey: uint24(minerKey),
            totalBids: 0,
            end: 0,
            overage: 0,
            collateral: collateral,
            highestBid: 0,
            highestBidder: address(0),
            reserved: 0
        });

        emit MinerCollateralAuctionOffered(collateral, msg.sender, uint24(minerKey));
    }

    function bidOnCollateralAuction(uint256 auctionId) public nonReentrant {

    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     * PRIVATE FUNCTIONALITY -- Abstract Contracts ONLY!!!
     *
     * For abstract contracts, the private functionality will be within their
     * very own section.  If this contract is not abstract, do not implement
     * private functions, and remove this comment block!
     *
     **************************************************************************/
  
}

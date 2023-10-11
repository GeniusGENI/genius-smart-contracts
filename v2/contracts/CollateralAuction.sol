// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2023. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./GeniusLib.sol";
import "./GeniusCore.sol";

//TODO update ICollateralVault with necessary functions
interface ICollateralVault {
    function existingCollaterals(address collateral) external returns (bool);
    function activeCollaterals(address collateral) external returns (bool);
    function price() external returns(uint256);
}

contract CollateralAuction is GeniusCore {

    mapping(address => uint256[]) _collateralAuctionUserStore;
    CollateralAuctionStorage[] internal _collateralAuctionPool;

    // Version 2 contracts -- public so they can be verified.
    IGeniusPublic public immutable v2genius;
    IMiners public immutable v2miners;
    ICalendarPublic public immutable v2calendar;
    ICollateralVault public immutable v2collateralVault;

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

    constructor() {
          // Set version 1 and version 2 contracts
        if (GENIUS_ENVIRONMENT == ENV_MAINNET) {
            //TODO implement logic properly!
            // Set Version 2
            // Check whether Version 2 contracts are valid.  Here, we will add an
            // additional check (other than the library) because we need to know if
            // these are indeed Genius v2 contracts.
       
            GeniusLib.checkForGenius(GENIUS_TOKEN_CONTRACT);
            GeniusLib.checkForGenius(GENIUS_MINERS_CONTRACT);
            GeniusLib.checkForGenius(GENIUS_CALENDAR_CONTRACT);
            GeniusLib.checkForGenius(GENIUS_COLLATERAL_VAULT_CONTRACT);

            // Set version 2 contracts
            v2genius = IGeniusPublic(GENIUS_TOKEN_CONTRACT);
            v2miners = IMiners(GENIUS_MINERS_CONTRACT);
            v2calendar = ICalendarPublic(GENIUS_CALENDAR_CONTRACT);
            v2collateralVault = ICollateralVault(GENIUS_COLLATERAL_VAULT_CONTRACT);

            // TODO: we need a way to verify that each of these contracts are
            // provably the expected contract.  I suggest we call a function that we
            // know is the contract.
            //
            // Example:
            // v2genius.totalSupply()
        }
        else if (GENIUS_ENVIRONMENT == ENV_TESTNET) {
            // Use the constructor parameters
            // Instead of using constructor parameters wouldn't it be better to just have them as constants?

            // Version 2
        }
        else {
            // Environment is assumed to be ENV_HARDHAT.
            // TODO: Johnathan, work your magic here :)  Set the contracts as
            // they are determined with the hardhat addresses.

            // Version 2
            // TODO: set these contracts the same exact way in the prior
            // conditional scope.  This way, we know that the code is working
            // properly.
        }
    }

    //TODO calldata uint24 minerKey + address collateral (single word)?
    function startCollateralAuction(uint256 minerKey, address collateral) external {
        //TODO check CV for 'active' collateral status
        if(!v2collateralVault.existingCollaterals(collateral)) revert GeniusLib.EInvalidCollateral();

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
  
}

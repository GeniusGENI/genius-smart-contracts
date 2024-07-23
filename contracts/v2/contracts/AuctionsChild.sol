// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
import "./AuctionsAbstract.sol";

/*******************************************************************************
 *
 * Genius Contract Name Here
 *
 * Explanation of the purpose of this contract.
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

contract AuctionsChild is AuctionsAbstract {
    /***************************************************************************
     *
     * Contract Construction: will always go at the top of the contract!
     *
     * Remove this comment block.  It is not necessary :)
     *
     **************************************************************************/


    constructor() {
       // Set version 1 contracts (if applicable)

       // Set version 2 contracts
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     * TODO: remove this comment line after reading: append name with v1/v2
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
     * Storage Data Structures
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * Memory Data Structures
     *
     *
     **************************************************************************/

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

    address public cacheTreasury;


    // Data that appears in both Genius v1 and v2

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

    // Data that appears in both Genius v1 and v2

    // Genius v1

    // Genius v2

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
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT-PRIVILEGED EXTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * EXTERNAL VIEWS only for the UI (not internal, not public)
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

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/


    /**
     * @dev Free for anyone to call :)  Probably a better idea for the other
     * contracts to call this ;)  For example, if the Grantor and Treasury
     * accounts to call this function, they can save the entire Genius ecosystem
     * a TON of gas costs.  If the Grantor or Treasury do not update this call,
     * then they risk the possibility of the prior account having the ability to
     * call a function or receive a payment!
     */
// TODO: consider created Cache contracts such as Grantor Cache, Treasury Cache...
// TODO: remove and use the Genius function built specifically for this :D
    function updateTreasuryCache(address _treasury) public returns(address treasury) {
        // if this call is coming from the main Genius token contract, then we
        // allow the address to be changed to any address specified.
        if (msg.sender == GENIUS_CONTRACT_TOKEN) {
            treasury = _treasury;
        }
        else {
            // else call the Genius contract to receive the new treasury
            treasury = _v2genius.treasury();
            // save the new treasury to storage
            cacheTreasury = treasury;
        }
    }


    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    function _firstBidAfter(MinerCollateralAuctionStorage memory auction)
        internal override {

        _v2genius.exile(msg.sender, auction.highestBid);

    }

    function _bidAfter(MinerCollateralAuctionStorage memory auction,
        uint256 _receiving) internal override {

            address priorBidder = auction.highestBidder;
            uint256 _bid = auction.highestBid;


            IERC1618.AccountingEntry[] memory journal
                = new IGeniusAccess.AccountingEntry[](2);
            IERC1618.TransferEvent[] memory txs
                = new IGeniusAccess.TransferEvent[](2);
// TODO: yea we could do ERC1618.batchTx :D <3

            journal[0] = IERC1618.AccountingEntry({
                account: priorBidder,
                normal: int88(int(_receiving)),
                mining: 0,
                exiled: -int88(int(_receiving)),
                none: 0
            });
            txs[0] = IERC1618.TransferEvent({
                from: EXILED_ACCOUNT,
                to: priorBidder,
                value: _receiving
            });

            journal[1] = IERC1618.AccountingEntry({
                account: msg.sender,
                normal: -int88(int(_bid)),
                mining: 0,
                exiled: int88(int(_bid)),
                none: 0
            });
            txs[1] = IERC1618.TransferEvent({
                from: msg.sender,
                to: EXILED_ACCOUNT,
                value: _bid
            });

            // STEP 4: handle accounting to return the prior bidder's funds,
            // minus the fee that will remain in the Exiled Supply, and exile
            // the tokens for the new bid.
            _v2genius.batch(journal, txs);
    }

    function _transferAfter(
        MinerCollateralAuctionStorage memory auction,
        address treasury,
        bool mintNft
    ) internal override returns (uint256 powerTokens, uint256 extraRevenue) {

            // TODO:
            // Add the Registered User in the first CCC!

// Transfer Option 1: set the Registered User to have access
// Transfer Option 2: set a Rewards Beneficiary
// Transfer Option 3: set a Co-Access account for the Miner
        // Since we are beyond the first day, anyone is allowed to transfer

        // STEP 3: calculate and distribute the auction's winnings
        OwnerCappedDistGenius memory dist
            = _ownerCappedDistGenius(auction.highestBid);
// TODO: this is the net amount to be removed from the exiled supply

        // NOTE: Since the supply is coming *from* the Exiled Supply, the net
        // amount may be different.  Now that we know the amount that is to
        // remain in the Exiled Supply.

// NOTE: we may be able to just ignore this...
//        dist.exile = dist.owner + dist.treasury - dist.exile;

        // STEP 3A: Release tokens to the prior owner
        IERC1618.AccountingEntry[] memory journal
            = new IGeniusAccess.AccountingEntry[](2);
        IERC1618.TransferEvent[] memory txs
            = new IGeniusAccess.TransferEvent[](2);

        journal[0] = IERC1618.AccountingEntry({
            account: auction.owner,
            normal: int88(int(dist.owner)),
            mining: 0,
            exiled: -int88(int(dist.owner)),
            none: 0
        });

        txs[0] = IERC1618.TransferEvent({
            from: EXILED_ACCOUNT,
            to: auction.owner,
            value: dist.owner
        });

        // STEP 3B: Release tokens to the treasury
        address cachet = _treasuryCache(treasury);
        journal[1] = IERC1618.AccountingEntry({
            account: cachet,
            normal: int88(int(dist.treasury)),
            mining: 0,
            exiled: -int88(int(dist.treasury)),
            none: 0
        });

        txs[1] = IERC1618.TransferEvent({
            from: EXILED_ACCOUNT,
            to: cachet,
            value: dist.treasury
        });

        // STEP 3C: Batch the transactions
        _v2genius.batch(journal, txs);

        // STEP 3D: Increment the Genius economy's extra revenue for the day :)
// TODO: we may change the location of the daily revenue to help gas costs...
        _v2calendar.increaseRevenue(dist.revenue);


        // STEP 5: if `mintNft` was enabled and this function was called by
        // an EOA other than the miner's prior owner...
        if (mintNft && msg.sender != auction.owner) {
            _v2nftController.mintNft(PackedMintNft({
                recipient: msg.sender,
                chances: uint96(PHI_NPOW_5),
                mode: MODE_GENIUS,
// TODO -- this is potentially problematic. Before highestBid was restricted to 88 bits
// review if weight should be increased or if we should trust weight to be max 88 bits
                weight: uint88(auction.highestBid),
                salt: 1
            }));
        }

        return (dist.owner, dist.revenue);
    }

    // Non override


    /**
     * @dev Breaks the amount into smaller parts for distribution within the
     * Genius economy.
     */
// TODO: move to Lib Genius
    function _ownerCappedDistGenius(uint256 amount)
        internal pure returns(OwnerCappedDistGenius memory dist)
    {
//        uint256 rtd = auction.highestBid - auction.firstBid;
//        uint256 sellerLiquidity = rtd * PHI_NPOW_2 / PHI_PRECISION;
//        uint256 excess = rtd - sellerLiquidity;
//        uint256 toAdvancedMiners = excess * PHI_NPOW_3 / PHI_PRECISION;
//        uint256 toOa = excess - (excess * PHI_NPOW_1 / PHI_PRECISION) - toAdvancedMiners;
        // ^-- distribution calculations have changed

        // Overflow not possible since amount is capped in the calling function
        // (maxvalue = 2^104-1 * 10^27 = ~193 bits
        unchecked {
            uint256 phiNpow1 = amount * PHI_NPOW_1;
            uint256 phiNpow4 = amount * PHI_NPOW_4;

// TODO: gas optimization
// Convert this to the the OWNER receiving the bias atomic unit (currently, Revenue
// receives any extra unit).
            dist = OwnerCappedDistGenius({
                owner: phiNpow1 / PHI_PRECISION,
                exile: phiNpow1 / PHI_PRECISION,
                treasury: phiNpow4 / PHI_PRECISION,
                // Prioritize `revenue` by giving it the remainder, which will
                // be a number slightly larger than its proper share, due to
                // non-floating numbers in solidity.
                revenue: amount - ((phiNpow1 << 1) + phiNpow4) / PHI_PRECISION
            });
        }
    }

    /**
     * @dev Checks the treasury account in cache.
     */
// TODO: remove this -- we don't wanna rely on it
    function _treasuryCache(address _treasury) internal returns(address treasury) {
        if (_treasury == cacheTreasury) {
            treasury = _treasury;
        }
        else {
            treasury = updateTreasuryCache(_treasury);
        }
    }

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

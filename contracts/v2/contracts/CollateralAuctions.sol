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

contract CollateralAuctions is AuctionsAbstract {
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

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

//Move to Collateral Auctions:

    function _offerMinerAfter(MinerCollateralAuctionStorage memory auction,
        uint256 genftId) internal override {

// TODO: consider incinerating 3.  Their default tier is 38.1% of the winning bid.
// Look at the OwnerCappedDistCredit for more information
        // STEP 1: do not allow the Genius token to be used for Collateral.
        // The end user will have to use the normal Auctions contract to
        // auction for Genius.
        //

        if (auction.collateral == GENIUS_CONTRACT_TOKEN) {
// TODO: make a unit test that will verify that offering a miner for auction
// will revert if the token is not VAULT_ACTIVE in the collateral vault.
            revert EInvalidCollateral();
        }

        // STEP 2: burn the GENFT as "payment" for this special feature :D
        _v2nftController.burnGenft(msg.sender, genftId);
    }

    function _firstBidAfter(MinerCollateralAuctionStorage memory auction)
        internal override {
// TODO: implement: if the collateral is the Native Token, handle that instead!
        if (!IERC20(auction.collateral)
            .transferFrom(msg.sender, address(this), auction.highestBid))
        {
            revert ETransfer(address(this), auction.highestBid);
        }

    }


    function _bidAfter(MinerCollateralAuctionStorage memory auction,
        uint256 _receiving) internal override {

        address priorBidder = auction.highestBidder;
        uint256 _bid = auction.highestBid;

        // PART A: receive the auction bid from the new bidder
// TODO: implement: if the collateral is the Native Token, handle that instead!
        if (!IERC20(auction.collateral)
            .transferFrom(msg.sender, address(this), _bid))
        {
            revert ETransfer(address(this), _bid);
        }

        // PART B: return 99.9% of the prior bid back to the prior bidder
// TODO: implement: if the collateral is the Native Token, handle that instead!
        if (!IERC20(auction.collateral).transfer(priorBidder, _receiving)) {
            revert ETransfer(priorBidder, _receiving);
        }
    }

    /**
     * @dev Default implementation of _transferAfter does nothing and returns default values.
     * Can be overridden by derived contracts if needed.
     */
    function _transferAfter(
        MinerCollateralAuctionStorage memory auction,
        address treasury,
        bool mintNft
    ) internal override returns (uint256 pownerTokens, uint256 extraRevenue) {

            // TODO:
            // Add the Registered User in the first CCC!

// Transfer Option 1: set the Registered User to have access
// Transfer Option 2: set a Rewards Beneficiary
// Transfer Option 3: set a Co-Access account for the Miner
// Transfer Option 4: GENFT to amplify the receiving collateral >D
// Transfer Option 5: GENFT to amplify the receiving collateral EVEN MORE >D
// Transfer Option 6: GENFT to directly issue a CV Miner for 90 Days!
//      --> This can be for people that don't want that shiz immediately ;x
        // Since we are beyond the first day, anyone is allowed to transfer

        // STEP 3: calculate and distribute the auction's winnings
// TODO: needs to accept the distribution cap for higher tiers.  See the comment
// in Core.sol (by the data structure declaration) for more information.
        OwnerCappedDistCredit memory dist
            = _ownerCappedDistCredit(auction.highestBid);

// NOTE: we may be able to just ignore this...
//        dist.exile = dist.owner + dist.treasury - dist.exile;

        // STEP 3A: Release tokens to the prior owner
// TODO: implement: if the collateral is the Native Token, handle that instead!
        if (!IERC20(auction.collateral).transfer(auction.owner, dist.owner)) {
            revert ETransfer(auction.owner, dist.owner);
        }

        // STEP 3B: Release tokens to the Vault
        //
        // Here is what is better for the GENI ecosystem:
        //
        // 1. If Genius is in Phase 3, then it's better for these collateral
        //    tokens to go directly into the Vault.
        //
        // 2. If Genius is *NOT* in Phase 3, then it's better for these
        //    collateral tokens to go to the Royalty Receiver, where they will
        //    then be created as 90-day Miners that ultimately will be ended
        //    with benevolence.

        unchecked {
            // Furthermore, although the collateral was determined to be active
            // within the Vault ~24 hours ago, it may not be active any more :(
// TODO: discuss
// If the vault is no longer active, how should the Royalty Receiver Contract
// respond?  Should it just be able to forward the tokens to the vault?  Should
// it be able to convert the tokens to the native token with some DEX?
            if (!IERC20(auction.collateral).transfer(
// TODO: implement: if the collateral is the Native Token, handle that instead!
// TODO: unit test: to verify that sending NATIVE TOKEN to either of these 2
// contracts works and does not fail.
                _v2genius.phase3()
                    ? GENIUS_CONTRACT_VAULT
                    : GENIUS_CONTRACT_NFT_ROYALTIES,
                dist.vault + auction.biddingFees
            )) {
                revert ETransfer(
                    GENIUS_CONTRACT_VAULT,
                    dist.vault + auction.biddingFees
                );
            }
        }

        // STEP 5: if `mintNft` was enabled and this function was called by
        // an EOA other than the miner's prior owner...
// TODO: how (or WHY?!) do we determine that this function was called by someone
// other than the prior owner / highest bidder?
        if (mintNft && msg.sender != auction.owner) {
            _v2nftController.mintNft(PackedMintNft({
                recipient: msg.sender,
                chances: uint96(PHI_NPOW_5),
                mode: MODE_PRECALC,
                weight: 0,
                salt: 1
            }));
        }

        return (dist.owner, dist.vault);
    }

    function _ownerCappedDistCredit(uint256 amount)
        internal pure returns(OwnerCappedDistCredit memory dist)
    {
        // Overflow not possible since amount is capped in the calling function
        // (maxvalue = 2^104-1 * 10^27 = ~193 bits
        unchecked {
            uint256 phiNpow2 = amount * PHI_NPOW_2;

            dist = OwnerCappedDistCredit({
                owner: phiNpow2 / PHI_PRECISION,
                // Prioritize the `vault` revenue by giving it the remainder,
                // which is a value slightly larger than its proper share due to
                // the non-floating point math of Solidity.
                vault: amount - phiNpow2 / PHI_PRECISION
            });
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

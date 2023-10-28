// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;
// TODO: replace the ERC20 contracts with the assembly equivalent
import "@openzeppelin/contracts/token/ERC20/extensions/draft-ERC20Permit.sol";
// TODO: Remix tests and gas reports to see how much less gas this shiz is :)
//import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "./AssemblyERC20/AssemblyERC20.sol";
import "./GeniusCore.sol";

/*******************************************************************************
 *
 * Genius IQ Feature Token
 *
 * This contract mints inactive Genius shares as an ERC20.  The shares are
 * considered inactive, but once they are burned, a Genius Miner will be created
 * from the Miners contract.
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

// TODO: Discuss: how about this contract is also "is INftController"?  Or at least
// the Genius Core implements access to the NFT Controller?  May help majorly simplify
// all of these GENFT hooks and GENFT implementations for abilities...
//
// TODO: Discuss: is it more appropriate for this to be an ERC1155?  ERC721?
contract InactiveShares is GeniusCore, AssemblyERC20, ERC20Permit {
    // ERC20 _name: "Genius IQ Feature Token"
    // ERC20 _symbol: "GIFT"
    // This will have the default 18 decimals :D
    constructor()
        AssemblyERC20("Genius IQ Feature Token", "GIFT")
// TODO: the permit  doesn't take in an abbreviation or anything?  Just the name?
// ...why does it even waste gas to grab the name?  Is it actually important?
        ERC20Permit("Genius IQ Feature Token")
// TODO: do we need to execute GeniusCore() to run (and not override) its constructor?
// apparently not...
//        GeniusCore()
        { }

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

    // The amount of GENI tokens that have been exiled.  `banished` is the least
    // amount of tokens will be exiled for eternity--to never again be admitted
    // into the Genius economy.  Banished.
    event GeniusExiled(address account, uint64 amount);//, uint64 banished);

// TODO: maybe do not do this event.
    event GeniusUnlocked(uint64 genius, uint88 shares);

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

    /**
     * @dev Takes GENI token and turns it into Genius IQ Feature Token.  Genius
     * Miners can be minted from these tokens.
     *
     * @param `_genius` the number of Genius to burn for GIFT
     * @param `_genftId` is the current Genius NFT Edition's token to burn
     */
    function tokenizeShares(uint256 _genius, uint256 _genftId)
        external nonReentrant
    {
        // STEP 1: Exile their Genius!
        _v2genius.exile(msg.sender, _genius);
        _v2nftController.burnGenft(msg.sender, _genftId);

        // STEP 2: Calculate the original amount of IQ Shares with this amount
        // of Genius and mint them! :)
        _mint(msg.sender, _genius * GENIUS_PRECISION / INITIAL_SHARE_RATE);

        emit GeniusExiled(msg.sender, uint64(_genius));
    }

    // Delegate Tokenize shares?

    /**
     * @dev Extracts the Genius from GIFT for minting Shares (via Genius Miner)
     * @param `owner` the account that owns the Genius
     * @param `amount` the number of GIFT tokens to burn as the input.
     * @return `genius` the amount of Genius released from the shares.
     * @return `shares` the raw number of IQ shares to be activated.
     */
    function extractGenius(address _owner, uint256 _amount)
        external nonReentrant returns(uint256 genius)
    {
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }

        // STEP 1: BURN them shares!!
        _burn(_owner, _amount);

        // STEP 2: Calculate the amount of Genius, minus the premium :)
        genius = baseGenius(_amount);
    }

    /**
     * @dev Calculates the minimum number of Shares that the end user will
     * receive for burning their GIFT.
     */
    function baseShares(uint256 _amount) public pure returns(uint256 shares) {
        shares = baseGenius(_amount) * SHARE_PRECISION / _v2miners.shareRate();
    }

    /**
     * @dev Calculates the minimum amount of Genius the end user will receive
     * for burning their GIFT.
     */
    function baseGenius(uint256 _amount) public pure returns(uint256 genius) {
        // Remove the GIFT token premium from the Genius amount.  This amount
        // remains in the Exiled supply indefinitely.
        unchecked {
            // Overflow not possible w/ _amount 0 through type(uint256).max
            genius = _amount - _amount * PHI_DIV_100 / PHI_PRECISION;
        }
    }

}

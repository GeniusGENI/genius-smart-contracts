// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2024. All Rights Reserved.
pragma solidity 0.8.26;
//import "./LibGenius.sol";
import "./Core.sol";

/*******************************************************************************
 *
 * Trustee Manager (Abstract)
 *
 * Genius Trustee Management data and functions
 *
 ******************************************************************************/

// TODO: implement
//      (1) Function to Assign the RU
//          (A) ...or CO.
//          (B) Function to keep on assigning the Beneficiary, unless it's an existing Miner with
//              Guaranteed set.
//          (C) Call a contract to automatically ask the contract to answer if they'll automatically
//              accept the assignment.
//      (2) Function for the RU / CO to accept the Trustee Assignment
//      (3) Function for the RU / CO to formally decline the Trustee Assignment
//      (4) Function for the RU / CO to resign
//      (5) Function for the RU / CO to replace themselves with another RU/CO Assignment (save gas
//          and just let people send the data to do these things.  For example, there could be a
//          function that is updateTrustee ? :) )
//      (5) Fallback if Replaced Assignee fails to respond to either decline, replace, etc.  (May
//          need extra data to store a timestamp...)
//      (6) Functionality for Trustee to transfer the Miner.
//      (7) Functionality for Beneficiary to scrape their rewards ;x
//      (8) Put the "lock" function here ;)
//      (9) Put the "unlock" ability here -- one would think it goes into the GENFT ability section;
//          however, the users won't realize it's a GENFT ability because it's considered a base
//          ability that doesn't burn a GENFT.  It just burns an NFT from the Controller.
//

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

abstract contract TrusteeManager is GeniusCore {
    /***************************************************************************
     *
     * Contract Construction: will always go at the top of the contract!
     *
     * Remove this comment block.  It is not necessary :)
     *
     **************************************************************************/

    constructor() {
    }

    /***************************************************************************
     *
     * EVENT LOGGING
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs
     *
     **************************************************************************/

// TODO: implement main interface for primary account registering Users
//    event AccountUserLocked(address indexed account, address indexed registeredUser);
//    event AccountUserUnlocked(address indexed account, address indexed registeredUser);
    event TrusteeAssigned(address indexed account, address indexed trustee);
    event TrusteeAccepted(address indexed account, address indexed trustee);
    event TrusteeDeclined(address indexed account, address indexed trustee);
    event TrusteeReplaced(address indexed account, address indexed trustee);
    event TrusteeResigned(address indexed account, address indexed trustee);

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     * TODO: remove this comment line after reading: append name with v1/v2
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * STORAGE DATA STRUCTURES
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * MEMORY DATA STRUCTURES
     *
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

    mapping(address => LibGenius.MinerAccountStorage) public minerAccount;

    // Does the Miner have a co-owner account that can receive Miner ownership?
    // To avoid unnecessarily reading this mapping, inspect the Miner Storage
    // Share Flags to see if the coOwner flag is set.
    mapping(address => mapping(uint256 => LibGenius.MinerTrusteeStorage))
        public minerCoAccess;

    // Does the Miner have a beneficiary account to where all rewards are sent?
    // To avoid this check, inspect the Miner Storage Share Flags to see if the
    // beneficiary flag is set.
    mapping(address => mapping(uint256 => address)) public minerBeneficiary;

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
     * GRANTOR(S) PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * ECOSYSTEM CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * GENIUS EDITION NFT ABILITIES
     * And any GENFT Ability, such as the NFT Controller's Base Abilities.
     *
     * Public Manual:
     *      https://geni.to/nft-guide
     *
     * All abilities have a...
     *      Phrase: the word to "call" to activate the ability.  This is the
     *          function name :)
     *      Effect: the result of calling the Phrase.
     *      Target: the thing that is effected by the Effect.  Base abilities
     *          can only affect the following targets: Royalty Receiver, Token,
     *          and Genius Miner.
     *      Cost: the number of (current edition) NFTs that will be sent to the
     *          incinerator to call the Phrase and reach the desired Effect.
     *
     *
     **************************************************************************/

    /**
     * @dev Lock or Unlock Trustee Assignment
     * @param param of the Miner's Owner / Key.  Since `param.key` is not
     * necessary, this will be the lock status to set to, and `param.reserved`
     * will be the treshold for the account status until revert.
     */
    function assignmentLock(LibGenius.MinerOwnerKey calldata param)
        external genftAbility
    {
        if (minerAccount[param.owner].status > param.reserved) {
            revert EUnauthorized();
        }
        minerAccount[param.owner].status = uint8(param.key);
    }

// TODO: suggestion!  Also have GENFT abilities to START ERA MINING.  As in,
// The end user must burn 1 GENFT to turn on this feature...

// TODO: suggestion!  Also have GENFT ability for allowing Reserve Data to be
// used?  This could be super valuable for a Miner to have extra abilities or
// something.... hmmm...

// TODO: gas optimization
// This COULD go into the Miners.sol contract, and then there's no need to call
// the internal function.... (nothing else is using this internal function, is
// it?)  Or maybe this would benefit the architecture AND the end user (in gas)
// for it to be reusable and return the state/share flags?
    function _setTrustee(
        LibGenius.MinerStorage memory miner,
        LibGenius.PackedAbilitySetTrust calldata param
    ) internal {
        // STEP 1: only Miners with WAIT_TRUST are allowed
        if (miner.state & MINER_STATE_WAIT_TRUST == 0) {
            revert EMinerNotEligible();
        }

        // STEP 2: Modify Miner information and setup trust accounts

        // Remove the WAIT_TRUST flag
        miner.state ^= MINER_STATE_WAIT_TRUST;

        // When the RU is not specified, we may add a CO ACCESS Trust
// TODO: gas optimization
// Is it a pip of gas less if we do == MINER_STATE_FLAG when we check flags? ;x
//
// Is it also a pip of gas less if we do > 0 instead of != 0 ?
// I BELIEVE IT IS, and therefore I am doing "> 0" from now on, starting here.
        if (param.ruAccess > 0) {
            // Nothing to do
            miner.state |= MINER_STATE_RUACCESS;
        }

        // NOTE: Owners are allowed (now) to add both an RU and CO.
// TODO: gas optimization
// The uint256 pack16s will turn into uint16
        if (param.trustee != address(0)) {
            miner.share |= MINER_SHARE_COACCESS;
            LibGenius.MinerTrusteeStorage memory trust;
            trust.trustee = param.trustee;
            trust.status = MINER_TRUSTEE_ASSIGNED;
            minerCoAccess[param.owner][param.key]
                = LibGenius.MinerTrusteeStorage({
                    trustee: param.trustee,
                    status: MINER_TRUSTEE_ASSIGNED
                });
// TODO: emit log that this was ASSIGNED!!!
        }

        if (param.beneficiary != address(0)) {
            miner.share |= MINER_SHARE_BENEFICIARY;
            minerBeneficiary[param.owner][param.key] = param.beneficiary;
        }
    }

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
     * PUBLIC ACCESS FUNCTIONALITY for the user and this contract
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

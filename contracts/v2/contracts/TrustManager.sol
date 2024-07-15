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
//      (X) Function to Assign the RU
//          (X) ...or CO.
//          (B) Function to keep on assigning the Beneficiary, unless it's an existing Miner with
//              Guaranteed set.
//          (X) Call a contract to automatically ask the contract to answer if they'll automatically
//              accept the assignment.
//      (X) Function for the RU / CO to accept the Trustee Assignment
//      (X) Function for the RU / CO to formally decline the Trustee Assignment
//      (X) Function for the RU / CO to resign
//      (X) Function for the RU / CO to replace themselves with another RU/CO Assignment (save gas
//          and just let people send the data to do these things.  For example, there could be a
//          function that is updateTrustee ? :) )
//      (X) Fallback if Replaced Assignee fails to respond to either decline, replace, etc.  (May
//          need extra data to store a timestamp...)
//      (6) Functionality for Trustee to transfer the Miner.
//      (7) Functionality for Beneficiary to scrape their rewards ;x
//      (X) Put the "lock" function here ;)
//      (X) Put the "unlock" ability here -- one would think it goes into the GENFT ability section;
//          however, the users won't realize it's a GENFT ability because it's considered a base
//          ability that doesn't burn a GENFT.  It just burns an NFT from the Controller.
//
// CHECK:
//      (1) When creating a miner, RU can be set (but no address is supplied!)
//      (2) When creating a miner, RU and CO can be set (address supplied is for the CO)
//      (3) When creating a miner, WAIT_TRUST can be set and no RU, CO, or RB (Rewards Beneficiary) is set.
//
// Newly discovered important items (for security)
//      (1) Need ability to LOCK_RB
//      (2) Manage Permit for ENDING EARLY (cannot end early without RU/CO permit!)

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

// TODO: make as a regular contract (does it NEED to be GeniusCore?) with the
// file renamed to TrustManager.sol or Trust.sol
abstract contract TrustManager is GeniusCore {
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
     * allow us to publicize all events.  Then again, maybe that is not a good
     * idea for people to use our events...?  Could it mess with our UIs
     *
     **************************************************************************/

// TODO: implement main interface for primary account registering Users
//    event AccountUserLocked(address indexed account, address indexed registeredUser);
//    event AccountUserUnlocked(address indexed account, address indexed registeredUser);
    event TrusteeAssigned(address indexed owner, address indexed trustee);
    event TrusteeAccepted(address indexed owner, address indexed trustee);
// TODO: should we have a log for "auto accepting"?
    event TrusteeDeclined(address indexed owner, address indexed trustee);
    event TrusteeReplaced(address indexed owner, address indexed trustee);
    event TrusteeResigned(address indexed owner, address indexed trustee);

    /**
     * @notice Trustees on a per-Miner basis
     */

    event MinerTrusteeAssigned(address indexed owner, address indexed trustee,
        uint24 minerKey);

    event MinerTrusteeAccepted(address indexed owner, address indexed trustee,
        uint24 minerKey);

    event MinerTrusteeDeclined(address indexed owner, address indexed trustee,
        uint24 minerKey);

    event MinerTrusteeReplaced(address indexed owner, address indexed trustee,
        uint24 minerKey);

    event MinerTrusteeResigned(address indexed owner, address indexed trustee,
        uint24 minerKey);

// TODO: gas optimization
// May as well do event packing... every byte saved is 3 gas.  is that even worth the
// packing?  Maybe...
    event RewardsBeneficiaryAssigned(
        address indexed account,
        address indexed beneficiary,
        uint24 minerKey
    );

    event RewardsBeneficiaryReplaced(
        address indexed account,
        address indexed newBene,
        address oldBene,
        uint24 minerKey
    );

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

    mapping(address => LibGenius.MinerOwnershipStorage) public minerOwnership;

    // Does the Miner have a co-owner account that can receive Miner ownership?
    // To avoid unnecessarily reading this mapping, inspect the Miner Storage
    // Share Flags to see if the coOwner flag is set.
    mapping(address => mapping(uint256 => LibGenius.TrustStorage))
        public minerTrust;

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

    /**
     * @dev Cannot be used with modifier {genftAbility}; validates the trustee
     * address is not null and is not the message sender.
     */
    modifier validTrustee(address _trustee) {
        if (_trustee == address(0) || _trustee == msg.sender) {
            revert EInvalidTrustee();
        }

        _;
    }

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
        if (minerOwnership[param.owner].trust.status > param.reserved) {
            revert EUnauthorized();
        }
        minerOwnership[param.owner].trust.status = uint8(param.key);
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

// TODO: need doc block

    /**
     * @dev Used only when creating a Miner or switching the Miner's WAIT_TRUST
     * from ON to OFF.
     * @param miner is the Miner's data
     * @param param is all of the user's (UI/dapp) parameters for Trustee info
     */
    function _setTrustees(
        LibGenius.MinerStorage memory miner,
// TODO:
// Since we are allowing users to LOCK_RB, have `param.ruAccess` be able to
// carry extra flags, such as the property becoming named `param.extraFlags`
// that support ruAccess, lockRb, and anything else that is related to the Trust
// and anything Trustee-related.
//
// TODO: turn into calldata once it becomes its own contract (and external privileged)
        LibGenius.PackedAbilitySetTrust memory param
    ) internal {
        // STEP 1: RU specified?
        if (param.ruAccess > 0) {
            // Nothing to do
            miner.state |= MINER_STATE_RUACCESS;
        }

        // STEP 2: Modify Miner information and setup trust accounts

        // When the RU is not specified, we may add a CO ACCESS Trust
// TODO: gas optimization
// Is it a pip of gas less if we do == MINER_STATE_FLAG when we check flags? ;x
//
// Is it also a pip of gas less if we do > 0 instead of != 0 ?
// I BELIEVE IT IS, and therefore I am doing "> 0" from now on, starting here.

// TODO:
// This logic looks WRONG!
// Note that the GENFT Ability is calling this...
// Re-use the logic that checks the status.
// Or simply have this be the first time the function is called? o.O

        // NOTE: Owners are allowed (now) to add both an RU and CO.
// TODO: gas optimization
// The uint256 pack16s will turn into uint16 -- and SHARE flags will be uint8

// TODO: UPDATE THIS IMPLEMENTATION TO MATCH THAT ON THE LUCID CHART!
// TODO: also review this code!  looks off!!  especially how that Trust Storage is created twice....?
        if (param.trustee != address(0) && param.trustee != param.owner) {
            // PART A: set the relevant flag into the Miner Share
            miner.share |= MINER_SHARE_COACCESS;

            // Assign (and have) the trust (automatically accept)
            LibGenius.TrustStorage memory trust;
            trust.trustee = param.trustee;
            trust.status = param.autoAccept == 0
                ? MINER_TRUSTEE_ASSIGNED
                : __autoAccept(param.trustee, param.owner, param.key);

            // Save the trust and log its assignment or acceptance
            minerTrust[param.owner][param.key] = trust;
            if (trust.status == MINER_TRUSTEE_ASSIGNED) {
                emit MinerTrusteeAssigned(param.owner, param.trustee, param.key);
            }
            else {
                emit MinerTrusteeAccepted(param.owner, param.trustee, param.key);
            }
        }

        if (param.beneficiary != address(0) && param.trustee != param.owner) {
            miner.share |= MINER_SHARE_BENEFICIARY;
            minerBeneficiary[param.owner][param.key] = param.beneficiary;
            emit RewardsBeneficiaryAssigned(
                param.owner,
                param.trustee,
                param.key
            );
        }
    }

// TODO: implement
// Note that if a beneficiary is already assigned...
//
// GENFT ABILITY:
//      (1) Can replace beneficiary with another address
//      (2) Can replace beneficiary with address(0); however, this will turn
//          disallow the beneficiary to ever be changed again!
//      (3) If state flag GUARANTEED is set, then DO NOT ALLOW THIS CHANGE.
//      (4) The beneficiary should always be allowed to remove themselves or
//          set another beneficiary?  unless Guaranteed?  gotta think about
//          this attack vector!
//      (5) can LOCK whatever beneficiary is set...so that no beneficiary can ever be selected again :D
//
// If the account is compromised, the best the attacker can do is replace the
// beneficiary and drain the rewards.  How can we solve this problem?  Perhaps
// we should do something like:
//
//      (1) instead of EXODUS flag, rename to "LOCK BENEFICIARY"?  This way,
//          the beneficiary cannot be changed.  So like, the end user SHOULD
//          lock this if they are positive that they want that beneficiary.
//      (2) this can prevent an attacker from stealing their gainz <3
//      (3) If guaranteed is set, then the Beneficiary is automatically locked;
//          however, the Beneficiary is the only one allowed to change the
//          Bene of a guaranteed one... should we allow that? =X  Gotta think
//          about this attack vector.

    function replaceBeneficiary() external {
// TODO: implement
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

    /**
     * @notice Sets the Trustee on the Mining Ownership level, not the per-Miner
     * level.
     * @param param has the following properties:
     *  `owner` will become the Trustee--the account user (or contract) that
     *      has authority to transfer Miner ownership away from the primary
     *      owner.
     *  `key` is the Miner's key for Miner Owner msg.sender (unused here), and
     *  `reserved` flags whether or not the Trustee is a contract with the
     *      ability to automatically accept the assignment.
     */
    function setOwnershipTrustee(LibGenius.MinerOwnerKey calldata param)
// TODO: public? -- no because the functionality must be compatible with doing things
// on a per-miner basis, and that basis works differently than this.
        external validTrustee(param.owner)
    {
        // STEP 1: assign the trustee
        LibGenius.TrustStorage memory trust = minerOwnership[msg.sender].trust;

        // STEP 2: if the status is REPLACED and 7 days have passed, then the
        // status is considered the same as ASSIGNED.
        unchecked {
            if (trust.status == MINER_TRUSTEE_REPLACED &&
                block.timestamp > trust.replacedOn + 7 days)
            {
                trust.status = MINER_TRUSTEE_ASSIGNED;
            }
        }
        __assignTrustee(trust, param, 0);

        // STEP 3: emit proper log
        if (trust.status == MINER_TRUSTEE_ASSIGNED) {
            emit TrusteeAssigned(msg.sender, param.owner);
        }
        else {
            emit TrusteeAccepted(msg.sender, param.owner);
        }

        // FINALLY: save/update the Trustee
        minerOwnership[msg.sender].trust = trust;
    }
// TODO: ^-- convert that function to be on an ownership/miner basis?  Maybe we
// save some contract byte size.

// TODO: replace the function below with the thingy on top...
    /**
     * @dev Sets the Miner's Trustee
     * @param param holds multiple properties:
     *  `owner` will become the Trustee--the account user (or contract) that
     *      has authority to transfer Miner ownership away from the primary
     *      owner.
     *  `key` is the Miner's key for Miner Owner msg.sender, and
     *  `reserved` flags whether or not the Trustee is a contract with the
     *      ability to automatically accept the assignment.
     */
    function _setMinerTrustee(LibGenius.MinerOwnerKey calldata param)
        internal validTrustee(param.owner)
    {
        // STEP 1: assign the trustee
        LibGenius.TrustStorage memory trust = minerTrust[msg.sender][param.key];

        // STEP 2: if the status is REPLACED and 7 days have passed, then the
        // status is considered the same as ASSIGNED.
        unchecked {
            if (trust.status == MINER_TRUSTEE_REPLACED &&
                block.timestamp > trust.replacedOn + 7 days)
            {
                trust.status = MINER_TRUSTEE_ASSIGNED;
            }
        }
        __assignTrustee(trust, param, 1);

        // STEP 3: emit proper log
        if (trust.status == MINER_TRUSTEE_ASSIGNED) {
            emit MinerTrusteeAssigned(msg.sender, param.owner, param.key);
        }
        else {
            emit MinerTrusteeAccepted(msg.sender, param.owner, param.key);
        }

        // FINALLY: save/update the Trustee
        minerTrust[msg.sender][param.key] = trust;
    }

// TODO: to save gas, this can go to the setOwnershipTrustee thingy?
// The 'status' can be packed/extracted into bits[4:2]
// ...so why not have `reserved` be:
//
// bits[2:0] = trustee status
// bits[3] = auto accept
// bits[4] = miner basis

// STEP 1: remove minerBasis
// STEP 2: consider making 1 big function 'setTrusteeStatus' that does all dis sheit? ;x
//      where bits[2:0] is actually the 'nextTrusteeStatus' :D
// TODO: can this just be 0x7 for short? =X
uint64 constant TRUST_PARAM_STATUS_MASK = 0x0000000000000007;
uint64 constant TRUST_PARAM_AUTO_ACCEPT = 2 ** 3;
uint64 constant TRUST_PARAM_MINER_BASIS = 2 ** 4;

// TODO: need to update private functions to be aware of packing for auto accept / miner basis
    /**
     * @notice Sets the Trustee on the Mining Ownership level, not the per-Miner
     * level.
     * @param param has the following properties:
     *  `owner` is account with ownership of the Trustee; msg.sender is now the
     *      registered trustee themselves.
     *  `key` is the Miner's key for Miner Owner msg.sender if this transaction
     *      is on a per-miner basis.
     *  `reserved` flags whether or not the Trustee is a contract with the
     *      ability to automatically accept the assignment.
     *      MINER_OWNERKEY_RESERVED_AUTOACCEPT = 2**0
     *      MINER_OWNERKEY_RESERVED_MINERBASIS = 2**1
     */
    function acceptTrustee(LibGenius.MinerOwnerKey calldata param, uint256 minerBasis) external {
        // STEP 1: load the proper trust information (per miner?)
        LibGenius.TrustStorage memory trust = minerBasis == 0
            ? minerOwnership[param.owner].trust
            : minerTrust[param.owner][param.key];

        // STEP 2: is the msg.sender allowed to accept the trustee assignment?
        // All of the conditions must be met:
        //      (1) msg.sender is the (next) trustee
        //      (2) Status is ASSIGNED *or* status is REPLACED
        if (msg.sender == trust.trustee
            && (trust.status == MINER_TRUSTEE_ASSIGNED
                || trust.status == MINER_TRUSTEE_REPLACED))
        {
            trust.status = MINER_TRUSTEE_ACCEPTED;

            // FINALLY: save the trust information
            if (minerBasis == 0) {
                minerOwnership[param.owner].trust = trust;
                emit TrusteeAccepted(param.owner, msg.sender);
            }
            else {
                minerTrust[param.owner][param.key] = trust;
                emit MinerTrusteeAccepted(param.owner, msg.sender, param.key);
            }
        }
        else {
            revert EUnauthorized();
        }
    }

    function declineTrustee(LibGenius.MinerOwnerKey calldata param) external {
        // STEP 1: load the proper trust information (per miner?)
        LibGenius.TrustStorage memory trust
            = param.reserved & TRUST_PARAM_MINER_BASIS == 0
                ? minerOwnership[param.owner].trust
                : minerTrust[param.owner][param.key];

        // STEP 2: is the msg.sender allowed to accept the trustee assignment?
        //
        // All of the conditions must be met:
        //      (1) msg.sender is the (next) trustee
        //      (2) Status is ASSIGNED *or* status is REPLACED
        //
        // A status of "replaced" is considered the same as Assigned, except the
        // Owner of the trust (not to be confused with the trustee) is not
        // allowed to re-assign another trust when the status is REPLACED.
        // Therefore, if this function is successful to decline the trustee
        // assignment, then the trustee status will ultimately return to be
        // ASSIGNED.

        if (msg.sender == trust.trustee
            && (trust.status == MINER_TRUSTEE_ASSIGNED
                || trust.status == MINER_TRUSTEE_REPLACED))
        {
            // FINALLY: let the world know of this action via event log, and
            // save the trust information, but to save gas, only do this if
            // necessary.
            if (param.reserved & TRUST_PARAM_MINER_BASIS == 0) {
                if (trust.status == MINER_TRUSTEE_REPLACED) {
                    // Update the status back to ASSIGNED
                    minerOwnership[param.owner].trust.status
                        = MINER_TRUSTEE_ASSIGNED;
                }
                emit TrusteeDeclined(param.owner, msg.sender);
            }
            else {
                if (trust.status == MINER_TRUSTEE_REPLACED) {
                    // Update the status back to ASSIGNED
                    minerTrust[param.owner][param.key].status
                        = MINER_TRUSTEE_ASSIGNED;
                }
                emit MinerTrusteeDeclined(param.owner, msg.sender, param.key);
            }
        }
        else {
            revert EUnauthorized();
        }
    }

// flag for whether it's ownership- or miner-based
    function resignTrustee(LibGenius.MinerOwnerKey calldata param) external {
        // STEP 1: load the proper trust information (per miner?)
        LibGenius.TrustStorage memory trust
            = param.reserved & TRUST_PARAM_MINER_BASIS == 0
                ? minerOwnership[param.owner].trust
                : minerTrust[param.owner][param.key];

        // STEP 2: is the msg.sender allowed to resign the trustee role?
        //
        // All of the conditions must be met:
        //      (1) msg.sender is the trustee
        //      (2) Status is ACCEPTED

        if (msg.sender != trust.trustee ||
            trust.status != MINER_TRUSTEE_ACCEPTED
        ) {
            revert EUnauthorized();
        }

        // FINALLY: save/update the trustee's status and tell the world that the
        // trustee has resigned and the trustee owner may assign another.
        if (param.reserved & TRUST_PARAM_MINER_BASIS == 0) {
            minerOwnership[param.owner].trust.status = MINER_TRUSTEE_ASSIGNED;
            emit TrusteeResigned(param.owner, msg.sender);
        }
        else {
            minerTrust[param.owner][param.key].status = MINER_TRUSTEE_ASSIGNED;
            emit MinerTrusteeResigned(param.owner, msg.sender, param.key);
        }
    }

// flag for whether it's ownership- or miner-based
    function replaceTrustee(
        LibGenius.MinerOwnerKey calldata param,
        address newTrustee
    ) external validTrustee(newTrustee) {
        // STEP 1: load the proper trust information (per miner?)
        LibGenius.TrustStorage memory trust
            = param.reserved & TRUST_PARAM_MINER_BASIS == 0
                ? minerOwnership[param.owner].trust
                : minerTrust[param.owner][param.key];

        // STEP 2: is the msg.sender allowed to replace the trustee?
        //
        // All of the conditions must be met:
        //      (1) msg.sender is the trustee
        //      (2) Status is ACCEPTED

        if (msg.sender != trust.trustee ||
            trust.status != MINER_TRUSTEE_ACCEPTED
        ) {
            revert EUnauthorized();
        }

        // STEP 3: set the trustee's new trustee and status
        trust.trustee = newTrustee;
        trust.replacedOn = uint40(block.timestamp);

// TODO: gas optimization
// Do we save gas when converting this 'if' into a ternary operator?
        // Will the user do the auto accept?
        if (param.reserved & TRUST_PARAM_AUTO_ACCEPT == 0) {
            // The user isn't concerned with auto acceptance
            trust.status = MINER_TRUSTEE_ASSIGNED;
        }
        else {
            // The user wants to ask the new trustee contract to automatically
            // accept their trustee assignment.  But will this new trustee
            // accept on a per-miner or ownership basis?
            trust.status = param.reserved & TRUST_PARAM_MINER_BASIS == 0
                ? __autoAccept(newTrustee, param.owner)
                : __autoAccept(newTrustee, param.owner, param.key);
        }

        // FINALLY: save/update the trustee's status and tell the world that the
        // trustee has resigned and the trustee owner may assign another.
        if (param.reserved & TRUST_PARAM_MINER_BASIS == 0) {
            minerOwnership[param.owner].trust = trust;
            emit TrusteeReplaced(param.owner, newTrustee);
        }
        else {
            minerTrust[param.owner][param.key] = trust;
            emit MinerTrusteeReplaced(param.owner, newTrustee, param.key);
        }
    }

    /**
     * @notice Allows the Trustee to transfer the Miner to their ownership.
     * @param param has the following properties:
     *  `owner` is account with ownership of the Trustee; msg.sender is now the
     *      registered trustee themselves.
     *  `key` is the Miner's key for Miner Owner msg.sender if this transaction
     *      is on a per-miner basis.
     *  `reserved` flags whether or not the Trustee is a contract with the
     *      ability to automatically accept the assignment.
     *      MINER_OWNERKEY_RESERVED_AUTO_ACCEPT = 2**0
     *      MINER_OWNERKEY_RESERVED_MINER_BASIS = 2**1
     */
    function trusteeTransfer(LibGenius.MinerOwnerKey calldata param)
        external virtual;

    /**
     * @dev Assigns the Trustee's status, reverting if it cannot be assigned.
     * @param trust Trust information located in memory
     * @param param holds multiple properties:
     *  `owner` will become the Trustee--the account user (or contract) that
     *      has authority to transfer Miner ownership away from the primary
     *      owner.
     *  `key` is the Miner's key for Miner Owner msg.sender, and
     *  `reserved` flags whether or not the Trustee is a contract with the
     *      ability to automatically accept the assignment.
     */
    function __assignTrustee(
        LibGenius.TrustStorage memory trust,
        LibGenius.MinerOwnerKey calldata param,
// TODO: update minerBasis to be embedded into param
        uint256 minerBasis
    ) private {
        // STEP 1: validate that the trustee may accept the assignment of a
        // (new) trustee.
        if (trust.status == MINER_TRUSTEE_OPEN ||
            trust.status == MINER_TRUSTEE_ASSIGNED)
        {
            // STEP 1: Assign the Trustee!
            trust.trustee = param.owner;

            // STEP 2: if flag isn't set that the Trustee is a contract, then we
            // are done assigning the Trustee!
            if (param.reserved == 0) {
                trust.status = MINER_TRUSTEE_ASSIGNED;
            }
            else {
                // Else automatically give trustee the opportunity to auto
                // accept the assignment.
                if (minerBasis == 0) {
                    // Do the auto accept on an OWNERSHIP BASIS
                    trust.status = __autoAccept(param.owner, msg.sender);
                }
                else {
                    // Do the auto accept on a PER-MINER BASIS
                    trust.status = __autoAccept(param.owner, msg.sender, param.key);
                }
            }
        }
        else {
            revert EUnauthorized();
        }
    }

//    /**
//     * @notice Assigns another user account to be able to manage access for all
//     * Genius Miners with the RUACCESS state.  For more information on RUs,
//     * visit https://geni.to/upgrades
//     *      -> Unlocked Features
//     *          -> Genius
//     *              -> Sub-Accounts
//     * @param trustee is the EOA/contract that will have RT permission, stored
//     * in the structure's `owner`.  Inside this structure, the `key` is treated
//     * as a true/false switch as to whether a Genius Trustee contract will be
//     * invoked to automatically accept the assignment.
//     */
//// TODO: pack these
//// TODO: consider removing this function or simplifying it to work with the setTrustee ability
//    function assignAccountTrustee(
//        LibGenius.MinerOwnerKey calldata trustee
//    ) external validTrustee(trustee.owner) {
////        // STEP 1: ensure that the input trustee is valid; the trustee cannot be
////        // the account owner nor can they be the null address!
////        if (trustee.owner == address(0) || trustee.owner == msg.sender) {
////            revert EInvalidTrustee();
////        }
//
//        // STEP 1: ensure that a registered trustee can now be added by the
//        // account owner.  Trustee can only be assigned by the account owner if
//        // the account's Trustee status is OPEN or ASSIGNED.
//        LibGenius.MinerAccountStorage memory account
//            = minerOwnership[msg.sender];
//
//        // If the status is REPLACED and it has been 7 days with no replacement
//        // response, then revert the status back to ASSIGNED, allowing the
//        // account owner to reassign another Trustee that is hopefully
//        // responsive this time :)
//        unchecked {
//            if (account.status == MINER_TRUSTEE_REPLACED &&
//                block.timestamp > account.replacedOn + 7 days
//            ) {
//                account.status = MINER_TRUSTEE_ASSIGNED;
//            }
//        }
//
//        if (account.status == MINER_TRUSTEE_OPEN ||
//            account.status == MINER_TRUSTEE_ASSIGNED
//        ) {
//            // STEP 2: register the new trustee
//            account.trustee = trustee.owner;
//
//            // STEP 3: if the trustee is a contract, attempt to auto accept the
//            // assignment.  Or else the end user will have to do this themselves
//            // with the contract's interface!
//// TODO: gas optimization
//// >0 or != 0 ?
//            if (trustee.key > 0) {
//                account.status = _autoAccept(trustee.owner);
//            }
//            else {
//                account.status = MINER_TRUSTEE_ASSIGNED;
//                emit TrusteeAssigned(msg.sender, trustee.owner);
//            }
//
//            // FINALLY: update the miner's ACCOUNT storage :)
//            minerOwnership[msg.sender] = account;
//        }
//// TODO: gas optimization
//// To save gas, let's not even revert.  cause yea... how much gas can we save?
//// Err, how much byte space can we save? ;)
//        else {
//            revert EUnauthorized();
//        }
//    }

    /**
     * @notice Assigns another user account to be able to manage access only for
     * a single Genius Miner.
     * @param trustee is the EOA/contract address
     * @param miner is the Genius Miner storage data
     * @param minerMeta is the MinerOwnerKey struct, where `reserved` is the
     * flag that determines if the user wants to attempt to have the trustee
     * auto-accept the assignment.
     */
    function _assignMinerTrustee(
        address trustee,
        LibGenius.MinerStorage memory miner,
        LibGenius.MinerOwnerKey calldata minerMeta
    ) internal {
        // STEP 1: ensure that a registered trustee can now be added by the
        // account owner.  Trustee can only be assigned by the account owner if
        // the account's Trustee status is OPEN or ASSIGNED.
        //
        // Note that the external function must ensure that minerMeta.owner is
        // the message sender!!
        LibGenius.TrustStorage memory account
            = minerTrust[minerMeta.owner][minerMeta.key];

        // If the status is REPLACED and it has been 7 days with no replacement
        // response, then revert the status back to ASSIGNED, allowing the
        // account owner to reassign another Trustee that is hopefully
        // responsive this time :)
        unchecked {
            if (account.status == MINER_TRUSTEE_REPLACED &&
                block.timestamp > account.replacedOn + 7 days
            ) {
                account.status = MINER_TRUSTEE_ASSIGNED;
            }
        }

        if (account.status == MINER_TRUSTEE_OPEN ||
            account.status == MINER_TRUSTEE_ASSIGNED
        ) {
            // STEP 2: register the new trustee
            account.trustee = trustee;

            // STEP 3: if the trustee is a contract, attempt to auto accept the
            // assignment.  Or else the end user will have to do this themselves
            // with the contract's interface!
// TODO: gas optimization
// >0 or != 0 ?
// TODO: research
// We are only doing the logic in this order (instead of if == 0, else) because
// it seems to yield the same amount of gas.
            if (minerMeta.reserved > 0) {
                account.status = __autoAccept(trustee, msg.sender);
            }
            else {
                account.status = MINER_TRUSTEE_ASSIGNED;
                emit TrusteeAssigned(msg.sender, trustee);
            }

            // FINALLY: update the miner's ACCOUNT storage :)
            minerTrust[minerMeta.owner][minerMeta.key] = account;
        }
// TODO: gas optimization
// To save gas, let's not even revert.  cause yea... how much gas can we save?
// Err, how much byte space can we save? ;)
        else {
            revert EUnauthorized();
        }

    }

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

// TODO: gas optimization
// Perhaps only this one needs to be non-reentrant?
    /**
     * @dev Ask a Trustee contract to automatically accept its assignment for
     * all of an Owner's Miners.
     * @param _contract to ask
     * @return status is the resulting status of the Trust's decision
     */
    function __autoAccept(address _contract, address _owner) private returns(uint8 status) {
// TODO: WAIT!!!!! should we be non-reentrant now?
// Or is it better for that to be wrapped by the external function calling this? ;x
        try ITrusteePublic(_contract).autoAcceptTrust(_owner)
            returns(uint256 accepted)
        {
            if (accepted > 0) {
                // The trustee ACCEPTED the assignment! :)
                status = MINER_TRUSTEE_ACCEPTED;
                emit TrusteeAccepted(_owner, _contract);
            }
        }
        catch {
            // Default
        }

        // By default, the assignment will not be accepted.  Since it is not
        // automatically accepted, the end user will have to just re-assign
        // another trustee later.
        status = MINER_TRUSTEE_ASSIGNED;
        emit TrusteeAssigned(_owner, _contract);
    }

    /**
     * @dev Ask a Trustee contract to automatically accept its assignment on a
     * per-Miner basis.
     * @param _contract to ask
     * @param _key for the owner's Miner
     * @return status is the resulting status of the Trust's decision
     */
    function __autoAccept(address _contract, address _owner, uint256 _key)
        private returns(uint8 status)
    {
        try ITrusteePublic(_contract).autoAcceptTrust(_owner, _key)
            returns(uint256 accepted)
        {
//            if (accepted == 0) {
//                status = MINER_TRUSTEE_ASSIGNED;
//                emit MinerTrusteeAssigned(_owner, _contract, _key);
//            }
            if (accepted > 0) {
                // The trustee ACCEPTED the assignment! :)
                status = MINER_TRUSTEE_ACCEPTED;
                emit MinerTrusteeAccepted(_owner, _contract, uint24(_key));
            }
        }
        catch {
            // Default
        }

        // By default, the assignment will not be accepted.  Since
        // it is not automatically accepted, the end user will have
        // to just re-assign another trustee later.
        status = MINER_TRUSTEE_ASSIGNED;
        emit MinerTrusteeAssigned(_owner, _contract, uint24(_key));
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

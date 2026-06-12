// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2024. All Rights Reserved.
pragma solidity 0.8.26;
import "./LibGenius.sol";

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
contract TrustManager {
    /***************************************************************************
     *
     * Contract Construction: will always go at the top of the contract!
     *
     * Remove this comment block.  It is not necessary :)
     *
     **************************************************************************/

//    constructor() {
//    }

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
     **************************************************************************/

    /***************************************************************************
     *
     *
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

    /**
     * @dev Copied directly from Core.sol because we do not need any of the
     * other bloat from GeniusCore.
     */
    modifier genftAbility {
        if (msg.sender != GENIUS_CONTRACT_NFT_CONTROLLER) {
            revert EUnauthorized();
        }
        _;
    }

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

    /**
     * @dev When a Miner is removed, the Miner Count is decremented and all
     * Trust-related items are removed.
     * @param param MinerOwnerKey combo, where `reserved` is the Miner Share
     * with the share information packed to be in the PACK16 position.
     */
    function removeMiner(LibGenius.MinerOwnerKey calldata param) external {
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }

        // Overflow not possible: `minerCount` is incremented upon creating a
        // miner, and it is only decremented when the miner ends and is deleted.
        unchecked {
            minerOwnership[param.owner].minerCount;
        }

        if (param.reserved & MINER_SHARE_PACK16_BENEFICIARY != 0) {
            delete minerBeneficiary[param.owner][param.key];
        }

        // Remove Co-Access data
        if (param.reserved & MINER_SHARE_PACK16_COACCESS != 0) {
            delete minerTrust[param.owner][param.key];
        }
    }

    /**
     * @dev When a miner is auctioned (transferred), these following operations
     * must be executed.
     * @param _param MinerOwnerKey, where `reserved` bits contain Share flags:
     *      bits[31:16] is the receiver's Miner Share
     *      bits[15:0] is the owner's Miner Share
     * @param _receiver is the account that will receive ownership of new miner
// TODO: consider renaming to `minerKey` to avoid any ambiguity
     * @return nextMinerKey for the receiver's Miner
     */
    function auctionMiningTransfer(
        LibGenius.MinerOwnerKey calldata _param,
        address _receiver
    ) external returns(uint24 nextMinerKey) {
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }

        unchecked {
            nextMinerKey = minerOwnership[_receiver].nextMinerKey++;
            ++minerOwnership[_receiver].minerCount;
            --minerOwnership[_param.owner].minerCount;
        }

        // Remove Owner's Trust information
        if (_param.reserved & MINER_SHARE_PACK16_BENEFICIARY > 0) {
            delete minerBeneficiary[_param.owner][_param.key];
        }

        if (_param.reserved & MINER_SHARE_PACK16_COACCESS > 0) {
            delete minerTrust[_param.owner][_param.key];
        }
    }

    /**
     * @dev Used while the Miners contract is creating a New Miner
     * @param _param is the MinerOwnerKey, where `reserved` bits are:
     *      bits[1:0] TRUST_
     * @param _miner is the new Miner
     * @return minerKey is the next key assigned to reference the Miner
     */
    function newMiner(
        LibGenius.PackedAbilitySetTrust calldata _param,
        LibGenius.MinerStorage memory _miner
    ) external returns(uint256 minerKey) {
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }

        // STEP 1: increment the Next Miner Key / Count
        LibGenius.MinerOwnershipStorage memory ownership
            = minerOwnership[_param.owner];

        unchecked {
            minerKey = ownership.nextMinerKey++;
            ++ownership.minerCount;
        }

        // STEP 2: setup this Miner's trust only if trust information is set
// TODO: will set more flags that have to do with the Genius Trust
//        if (_hasTrust(_param.flags) > 0) {
// TODO: gas optimization
// Please have a second look at this for best gas optimization and gas policies
//        if (_param.ruAccess > 0 || _param.trustee != address(0) || _param.beneficiary != address(0)) {

// TODO: gas optimization
// Actuallllly, we ONLY need the key to be set within the trust params if the
// miner has a CO or RB.
        if (_param.trustee != address(0) || _param.beneficiary != address(0)) {

            // Setup the Trust
// TODO: gas optimization
// Would we just save gas overall if _setTrustees (and the NFT controller, and
// the Miners GENFT Ability function) were just 'memory' instead of 'calldata'?
// It depends how much it is worth it... as in: it depends on how much gas this
// abi.encode consumes!
//            _param.key = minerKey;

            // Convert the `_param` calldata to memory, since we have to write
            // the key :(
// TODO: ^-- gas optimization
            LibGenius.PackedAbilitySetTrust memory data
                = LibGenius.PackedAbilitySetTrust({
                    owner: _param.owner,
                    key: uint24(minerKey),
                    ruAccess: _param.ruAccess,
                    autoAccept: _param.autoAccept,
                    trustee: _param.trustee,
                    beneficiary: _param.beneficiary
                });

            /**
             * @dev THIS IS COPIED FROM {_setTrustees} FOR GAS EFFICIENCY!
             * Ensure that this code is the source of the code for {setTrustees}
             * and that both implementations are identical!
             */
            // STEP 1: RU specified?
            if (_param.ruAccess > 0) {
                // Nothing to do
                _miner.state |= MINER_STATE_RUACCESS;
                ownership.trust = LibGenius.TrustStorage({
                    trustee: _param.trustee,
                    status: MINER_TRUSTEE_ASSIGNED,
                    // Stamped at assignment time; verify against the trust
                    // specs whether this should remain 0 until an actual
                    // replacement occurs (see reminders).
                    replacedOn: uint40(block.timestamp)
                });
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
            if (_param.trustee != address(0) && _param.trustee != _param.owner)
            {
                // PART A: set the relevant flag into the Miner Share
                _miner.share |= MINER_SHARE_COACCESS;

                // Assign (and have) the trust (automatically accept)
                LibGenius.TrustStorage memory trust;
                trust.trustee = _param.trustee;
                trust.status = _param.autoAccept == 0
                    ? MINER_TRUSTEE_ASSIGNED
                    : _autoAccept(_param.trustee, _param.owner, _param.key);

                // Save the trust and log its assignment or acceptance
                minerTrust[_param.owner][_param.key] = trust;
                if (trust.status == MINER_TRUSTEE_ASSIGNED) {
                    emit MinerTrusteeAssigned(_param.owner, _param.trustee,
                        _param.key);
                }
                else {
                    emit MinerTrusteeAccepted(_param.owner, _param.trustee,
                        _param.key);
                }
            }

            if (_param.beneficiary != address(0) &&
                _param.trustee != _param.owner)
            {
                _miner.share |= MINER_SHARE_BENEFICIARY;
                minerBeneficiary[_param.owner][_param.key] = _param.beneficiary;
                emit RewardsBeneficiaryAssigned(
                    _param.owner,
                    _param.trustee,
                    _param.key
                );
            }
            /**
             * @dev END SOURCE COPY FROM {_setTrustees}
             */
        }

        // STEP 3: save/update Miner Ownership
        minerOwnership[_param.owner] = ownership;
    }

    /**
     * @dev Used only when creating a Miner or switching the Miner's WAIT_TRUST
     * from ON to OFF.
     * @param miner is the Miner's data
     * @param param is all of the user's (UI/dapp) parameters for Trustee info
     */
    function setTrustees(
        LibGenius.MinerStorage memory miner,
// TODO:
// Since we are allowing users to LOCK_RB, have `param.ruAccess` be able to
// carry extra flags, such as the property becoming named `param.extraFlags`
// that support ruAccess, lockRb, and anything else that is related to the Trust
// and anything Trustee-related.
//
// TODO: turn into calldata once it becomes its own contract (and external privileged)
        LibGenius.PackedAbilitySetTrust calldata param
    ) external {
        if (msg.sender == GENIUS_CONTRACT_MINERS) {
            _setTrustees(miner, param);
        }
        // Else if msg.sender != GENIUS_CONTRACT_MINERS
        else {
            revert EUnauthorized();
        }
    }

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

    function replaceBeneficiary() external genftAbility {
// TODO: implement
    }

    /**
     */
    function enableOnchainData() external genftAbility {
// TODO: figure out the whole "onchain" data and reserved data thing.
// 1: reserved data can simply belong to the new contract that implements new miner shiz.
// 2: the 'extra' data I guess is shared between other apps/contracts? o.O
    // Once this is turned on...it'll always remain turned on!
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

        // STEP 3: validate that the trustee may accept the assignment of a
        // new trustee.
        if (trust.status == MINER_TRUSTEE_OPEN ||
            trust.status == MINER_TRUSTEE_ASSIGNED)
        {
            // STEP 3A: Assign the Trustee!
            trust.trustee = param.owner;

            // STEP 3B: if flag isn't set that the Trustee is a contract, then we
            // are done assigning the Trustee!
            if (param.reserved == 0) {
                trust.status = MINER_TRUSTEE_ASSIGNED;
            }
            else {
                // Automatically give the trustee the opportunity to auto accept
                // on a PER-ACCOUNT BASIS
                trust.status = _autoAccept(param.owner, msg.sender);
            }
        }
        else {
            revert EUnauthorized();
        }

        // STEP 4: emit proper log
        if (trust.status == MINER_TRUSTEE_ASSIGNED) {
            emit TrusteeAssigned(msg.sender, param.owner);
        }
        else {
            emit TrusteeAccepted(msg.sender, param.owner);
        }

        // FINALLY: save/update the Trustee
        minerOwnership[msg.sender].trust = trust;
    }

    /**
     * @notice Sets the Trustee on the Mining Ownership level, not the per-Miner
     * level.  With this function, the assigned trustee (msg.sender) accepts the
     * Trustee assignment given to them.
     * @param param has the following properties:
     *  `owner` is account with ownership of the Trustee; msg.sender is now the
     *      registered trustee themselves.
     *  `key` is the Miner's key for Miner Owner msg.sender if this transaction
     *      is on a per-miner basis.
     *  `reserved` flags whether or not the Trustee is a contract with the
     *      ability to automatically accept the assignment, and whether that
     *      acceptance will be on a per-miner basis or a per-account basis.
     */
    function acceptAssignment(LibGenius.MinerOwnerKey calldata param) external {
        // STEP 1: load the proper trust information (per miner?)
        LibGenius.TrustStorage memory trust
            = param.reserved & TRUST_PARAM_MINER_BASIS == 0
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
            if (param.reserved & TRUST_PARAM_MINER_BASIS == 0) {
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

    /**
     * @notice Formally declines the Trustee assignment
     * @param param has the following properties:
     *  `owner` is account with ownership of the Trustee; msg.sender is now the
     *      registered trustee themselves.
     *  `key` is the Miner's key for Miner Owner msg.sender if this transaction
     *      is on a per-miner basis.
     *  `reserved` flags whether or not the Trustee is a contract with the
     *      ability to automatically accept the assignment, and whether that
     *      acceptance will be on a per-miner basis or a per-account basis.
     */
    function declineAssignment(LibGenius.MinerOwnerKey calldata param) external {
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

    /**
     * @notice Formally resigns being the Trustee
     * @param param has the following properties:
     *  `owner` is account with ownership of the Trustee; msg.sender is now the
     *      registered trustee themselves.
     *  `key` is the Miner's key for Miner Owner msg.sender if this transaction
     *      is on a per-miner basis.
     *  `reserved` flags whether or not the Trustee is a contract with the
     *      ability to automatically accept the assignment, and whether that
     *      acceptance will be on a per-miner basis or a per-account basis.
     */
    function resign(LibGenius.MinerOwnerKey calldata param) external {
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

    /**
     * @notice Replaces the Trustee with a newly suggested trustee.  This action
     * resigns the currently ACCEPTED Trustee.
     * @param param has the following properties:
     *  `owner` is account with ownership of the Trustee; msg.sender is now the
     *      registered trustee themselves.
     *  `key` is the Miner's key for Miner Owner msg.sender if this transaction
     *      is on a per-miner basis.
     *  `reserved` flags whether or not the Trustee is a contract with the
     *      ability to automatically accept the assignment, and whether that
     *      acceptance will be on a per-miner basis or a per-account basis.
     * @param newTrustee is the new trustee to be assigned (elected)
     */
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
                ? _autoAccept(newTrustee, param.owner)
                : _autoAccept(newTrustee, param.owner, param.key);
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
     *  `reserved` stores much packed data:
     *      bits[7:0] -- Miner State
     *      bits[15:8] -- Miner Share (flags only).  In addition, the Miner
     *          Share uses the following reserved bits:
     *              bit[8] -- AUTO_ACCEPT (new trustee auto accept called)
     *              bit[9] -- VIA_RU (the RU invokes the transfer)
     *              bit[10] - VIA_CO (the CO Access user invokes the transfer)
     */
    function transferToTrustee(LibGenius.MinerOwnerKey calldata param) external {
// TODO: implement
// The OWNER of the trust and the trustee should be able to call this.
// maybe another param needs to be TRUST_PARAM_TX_BY_OWNER = 2 ** 2;

// TODO: implement
// reserved bits[47:32] can be the Miner Transfer 'flags' =X

// TODO: discuss
// When transferring a miner, what information is the authorized user allowed to
// change about the Miner?
//
// State: (make a secured "mask" to prevent malicious user manipulation!)
//  (1) Comment
//  (2) LOCK_RB
//  (3) EXTRA_DATA
//  (4) RSPREMIUM -- MUST PRESERVE THIS VALUE
//  (5) WAIT_TRUST
//  (6) RUACCESS
//  (7) UNDER AUCTION: SET TO ZERO (revert if current value is 1)
//  (8) GUARANTEED (revert if current value is 1)
//
// Share: (also make a secured "mask" to prevent malicious user manipulation!)
//  (1-3) MUST PRESERVE (it's part of the Share Amount!)
//  (4) Shares Beneficiary
//  (5) Co Owner access
//  (6) Shares Released -- MUST PRESERVE THIS VALUE
//  (7) Credit -- MUST PRESERVE THIS VALUE (and invoke the Vault to transfer)
//  (8) Policy -- MUST PRESERVE THIS VALUE
//
// ^-- Dang!  This needs to also be updated for the Auctions =X

        // Trustee CANNOT transfer a Miner if...
        //
        //  (1) It is not the trustee
        //  (2) It has not accepted the trustee assignment
        //  (3) The Miner is under auction
// TODO: need review on these rules!!!

// TODO: implement
// Finish implementation!


        // STEP 1: call the Miners contract to receive the Miner's information
        // along with commencing the transfer for the Miners contract data.


        // STEP 2: verify that msg.sender is authorized to perform the transfer.
        // All of the following must be true:
        //
        // Share:
        //  (1) CO Access is set (if flag specifies the user is the CO Owner)
        //
        // State:
        //  (2) Auction IS FALSE
        //  (3) RU Access is set (if flag specifies the user is Owner's Trustee)
        //
        //  Miner Setup:
        //  (4) Miner exists :)
        //  (5) msg.sender is the owner of the miner (flag will specify who is
        //      the msg.sender in this context)
        //      OR: msg.sender is the RU
        //      OR: msg.sender is the CO

        // STEP 4: modify (transfer) existing Miner and add/transfer relevant
        // data.
        //
        // --> Genius Credit
        // --> Beneficiary information (if LOCK_RB is set)
        // --> Reserved Data (if there's an LEM reward or extra data enabled)

        // STEP 5: save Miner's Trust information -- any CO specified, or new
        // RB specified (if LOCK_RB is False).

        // STEP 6: do we need the Trustee to Auto Accept the trust?

        // STEP 7: save new Miner's data -- Miner Storage and Comment

        // STEP 8: clean up (delete) data from prior owner for rebate

        // FINALLY: log the transfer :)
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
    function _autoAccept(address _contract, address _owner)
        internal returns(uint8 status)
    {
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
    function _autoAccept(address _contract, address _owner, uint256 _key)
        internal returns(uint8 status)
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

    /**
     * @notice Non-gated version of {setTrustees}
     * @dev THIS IS COPIED TO {setTrustees} FOR GAS EFFICIENCY!  Ensure that
     * this code is the source of the code for {setTrustees} and that both
     * implementations are identical!
     */
    function _setTrustees(
        LibGenius.MinerStorage memory _miner,
        LibGenius.PackedAbilitySetTrust calldata _param
    ) internal {
        /**
         * @dev THIS IS COPIED FROM {_setTrustees} FOR GAS EFFICIENCY!  Ensure
         * that this code is the source of the code for {setTrustees} and that
         * both implementations are identical!  Note that this code will have 1
         * additional scope of white space.
         */
        // STEP 1: RU specified?
        if (_param.ruAccess > 0) {
            // Nothing to do
            _miner.state |= MINER_STATE_RUACCESS;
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
        if (_param.trustee != address(0) && _param.trustee != _param.owner)
        {
            // PART A: set the relevant flag into the Miner Share
            _miner.share |= MINER_SHARE_COACCESS;

            // Assign (and have) the trust (automatically accept)
            LibGenius.TrustStorage memory trust;
            trust.trustee = _param.trustee;
            trust.status = _param.autoAccept == 0
                ? MINER_TRUSTEE_ASSIGNED
                : _autoAccept(_param.trustee, _param.owner, _param.key);

            // Save the trust and log its assignment or acceptance
            minerTrust[_param.owner][_param.key] = trust;
            if (trust.status == MINER_TRUSTEE_ASSIGNED) {
                emit MinerTrusteeAssigned(_param.owner, _param.trustee,
                    _param.key);
            }
            else {
                emit MinerTrusteeAccepted(_param.owner, _param.trustee,
                    _param.key);
            }
        }

        if (_param.beneficiary != address(0) &&
            _param.trustee != _param.owner)
        {
            _miner.share |= MINER_SHARE_BENEFICIARY;
            minerBeneficiary[_param.owner][_param.key] = _param.beneficiary;
            emit RewardsBeneficiaryAssigned(
                _param.owner,
                _param.trustee,
                _param.key
            );
        }
        /**
         * @dev END SOURCE COPY.  Note that this code will have 1 additional
         * scope of white space.
         */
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

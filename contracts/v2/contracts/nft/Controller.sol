// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
import "../Core.sol";
import "../vendors/solady/ERC721.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155.sol";

/*******************************************************************************
 *
 * NFT Controller
 *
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

error EEditionAlreadyExists();
error ENoEditionsAvailable();
error EBlockhashUnknown();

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

uint40 constant NFT_001_EDITION_LAUNCH = 1691900147;

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract NftController is GeniusCore, ERC721 { //, IERC1155Receiver {
    constructor() {
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
        _v2trust = ITrustManagerAccess(GENIUS_CONTRACT_TRUST);
        _v2vault = IVaultPublic(GENIUS_CONTRACT_VAULT);

        // Migrate prior Genius NFT editions to this new contract
        editions.push(V1_GENIUS_CONTRACT_NFT_001_EDITION);
        editionStorage[V1_GENIUS_CONTRACT_NFT_001_EDITION] = EditionStorage({
            startTime: NFT_001_EDITION_LAUNCH,
            reserved: 0
        });
    }

    /***************************************************************************
     *
     *
     * ERC-721 Abstract
     *
     *
     **************************************************************************/

    function name() public pure override returns (string memory) {
        return "Genius AI Controller Key";
    }

    function symbol() public pure override returns (string memory) {
        return "GKEY";
    }

    function tokenURI(uint256 id) public pure override returns (string memory) {
    }

    /**
     * @notice Locks to prevent a Genius Trustee from being registered
     * @param _receiver (if not null) will automatically receive the NFT key :)
     */
    function abilityLockRegistration(address _receiver) external {
        // STEP 1: Lock trustee registration!  Call will revert if trustee
        // registration is NOT already open.
//        _v2miners.lockRegistration(msg.sender);
        _v2trust.assignmentLock(LibGenius.MinerOwnerKey({
            owner: msg.sender,
            key: MINER_TRUSTEE_LOCKED,
            reserved: MINER_TRUSTEE_OPEN
        }));

        // STEP 2: mint the Genius AI Key NFT so the user can later unlock!
        //
        // If the `_receiver` is blank, then the account owner receives the key.
        // The account owner is going to want to transfer this to some other
        // account right away!  In the case that their account becomes
        // compromised, they definitely do not want the hacker to have access to
        // this key!
        _mint(
            _receiver == address(0) ? msg.sender : _receiver,
            uint256(uint160(msg.sender))
        );

        // FINALLY: let the world know!
        emit AbilityLockRegistration(msg.sender, _receiver);
    }

    /**
     * @notice Unlocks the ability for Genius Trustees to be registered
     * @param _keyId is the ID of the key (NFT) that unlocks the account
     */
    function abilityUnlockRegistration(uint256 _keyId) external {
        // STEP 1: ensure that this user is the owner of the account key
        if (_ownerOf(_keyId) != msg.sender) {
            revert EUnauthorized();
        }

        // STEP 2: Unlock trustee registration! :)  Call will revert if trustee
        // registration is NOT already locked.
        _v2trust.assignmentLock(LibGenius.MinerOwnerKey({
            owner: address(uint160(_keyId)),
            key: MINER_TRUSTEE_OPEN,
            reserved: MINER_TRUSTEE_LOCKED
        }));

        // STEP 3: burn the key so it cannot be used again :D
        _burn(_keyId);

        // FINALLY: let the world know!
        emit AbilityUnlockRegistration(address(uint160(_keyId)), msg.sender);
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Genius v2
    ICalendarAccess internal immutable _v2calendar;
    ITrustManagerAccess internal immutable _v2trust;
    IVaultPublic internal immutable _v2vault;

    /***************************************************************************
     *
     *
     * Event Logging
     *
     *
     **************************************************************************/

    event NewEdition(address _edition);
    event EditionExpelled(address _edition);

    event GenftNewClaim(address indexed account, uint256 index, uint40 readyBlock);
    event GenftClaimed(address indexed account, uint256 genftId);
    // NOTE: no event is emitted if the end user's claim does not yield a GENFT
    event GenftClaimedBatch(address indexed account, uint256[] genftId);

    /***************************************************************************
     *
     *
     * GENFT Ability Events
     *
     *
     **************************************************************************/

    event AbilityLockRegistration(address indexed account, address receiver);
    event AbilityUnlockRegistration(address indexed account, address caller);

    event AbilityExtendMiner(
        address indexed powner,
        uint24 minerKey,
        uint16 originalPromise,
        uint16 newPromise
    );

    event AbilityMinerCancel(
        address indexed powner,
        uint24 minerKey,
        uint64 genius,
        uint16 promiseDays,
        uint8 shareFlags,
        uint88 shares
    );

    event AbilityMinerUpgraded(address indexed powner, uint24 minerKey,
        uint64 genius, uint88 shares);

    event AbilitySetTrust(
        address indexed powner,
        address trustee,
        address beneficiary,
        uint24 minerKey,
        uint8 ruAccess
    );

    event AbilityMinerGuaranteed(address indexed powner, uint24 minerKey);

    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/

     struct EditionStorage {
        uint40 startTime;
        uint216 reserved;
     }

    struct ClaimStorage {
        // When ready block number is further in history than the number of
        // block hashes saved by the EVM (256 blocks), the claim will expire :(
        // And therefore, we will push the `readyBlock` up to the current block
        // plus the GENFT_READY_BLOCKS amount.
        uint40 readyBlock;

        // Total number of chances out of PHI_PRECISION
        // NOTE: 2^96/10^27 = 79.22.  So technically, the "chances" can be
        // almost 80x higher than expected.  Which the intention will be to mint
        // a GENFT that is ultimately a much higher rarity class.
        //
        // NOTE: `chances` of 0 means that this is an invalid claim storage, as
        // in: the end user already claimed their chance to win an NFT! :)
        //
        uint96 chances;
        uint32 weight;
        uint40 salt;
    }

    // When we only have the Miner's Genius amount and we want the Share Weight,
    // the latest day's Share Rate (needed to calculate the amount of Shares) is
    // cached in storage.
    struct DayShare {
        uint24 day;
        uint64 shareRate;
        uint168 unused;
    }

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

    // Genius v2

    // List of all editions.  These will stop being in order when an edition is
    // expelled for security reasons or because of a serious launch issue -- if
    // either of those events ever happen.
    address[] public editions;

    // Genius NFT Minting regulations:  End users can only mint one Genius NFT
    // per block, and when they "win" a GENFT from transacting, they will have
    // to later claim the GENFT once it is ready -- within 2 blocks.
    mapping(address => ClaimStorage[]) public claimStorage;
    mapping(address => uint256) public lastClaimBlock;

    // All edition information storage (mapping)
    mapping(address => EditionStorage) public editionStorage;

    // Storage for only the current edition information
    address internal _latestEdition;
//    EditionStorage

    DayShare internal _dayShare;

    // mapping variable to check if the _recipient received a NFT in current
    // block with the same "salt" for the hash.  The value stored in this
    // mapping is the salt used.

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

    /***************************************************************************
     *
     *
     * Cache Data Structs
     *
     *
     **************************************************************************/

    /**
     * @dev This struct is for compatibility with v1 RRC and Editions contracts
     */
    struct StandardEdition {
        address editionAddress;
        uint56 id;
        uint40 startTime;
    }

    /***************************************************************************
     *
     *
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

    modifier oneClaimProcessPerBlock() {
        // Revert if the end user already claimed a single NFT or claimed all
        // NFTs during this block.
        if (block.number <= lastClaimBlock[msg.sender]) {
            revert EOnlyClaimOncePerBlock();
        }

        _;
    }

    modifier onlyGeniusContracts {

        if (msg.sender == GENIUS_CONTRACT_AUCTIONS ||
            msg.sender == GENIUS_CONTRACT_COLLATERAL_AUCTIONS ||
            msg.sender == GENIUS_CONTRACT_CALENDAR ||
            msg.sender == GENIUS_CONTRACT_MINERS ||
            msg.sender == GENIUS_CONTRACT_VAULT ||
            msg.sender == GENIUS_CONTRACT_TOKEN ||
            msg.sender == GENIUS_CONTRACT_REWARDS
        ) {
            _;
        }
        else {
            revert EUnauthorized();
        }
    }

    /***************************************************************************
     *
     *
     * GRANTOR(S) PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev add a new edition
     * @dev called by only owner, edition id starts from 1
     * @param _newEdition address of a new edition
    */
    function newEdition(address _newEdition, uint256 reserved)
        external onlyGrantor
    {
        if (_newEdition == address(0)) {
            revert ENullAddress();
        }

        // STEP 1: ensure that the edition does not already exist
        if (editionStorage[_newEdition].startTime > 0) {
            revert EEditionAlreadyExists();
        }

        // STEP 2: add the new edition to the list of editions
        editions.push(_newEdition);

        // STEP 3: save to storage
        editionStorage[_newEdition] = EditionStorage({
            startTime: uint40(block.timestamp),
            reserved: uint216(reserved)
        });

        // FINALLY: Set the current edition in storage
        _latestEdition = _newEdition;
        emit NewEdition(_newEdition);
    }

     /**
      * @dev Removes an edition from history -- likely due to a security flaw.
      * @dev called by only grantor
      * @param _edition to expel
      */
    function expelEdition(address _edition) external onlyGrantor {
//        if (msg.sender != _v2genius.grantor()) {
//            revert EUnauthorized();
//        }

        // STEP 1: verify that the supplied parameter is a valid edition and
        // that there are even any editions to expel.
        if (_edition == address(0)) {
            revert ENullAddress();
        }

        uint256 numEditions = editions.length;
        // We check if the length is 0 because the Grantor could decide to expel
        // ALL editions for security reasons.
        if (numEditions == 0) {
            return;
        }

        if (editionStorage[_edition].startTime == 0) {
            revert EEditionNotFound();
        }

        // STEP 2: remove the edition from the historical list
        uint256 i;
        do {
            if (editions[i] == _edition) {
                // if we are expelling the latest edition, then our work here is
                // simplified: pop off the most recent historical edition,
                // delete the mapping (at the end of the function), and reset
                // the _latestEdition storage to the null address.
                unchecked {
                    if (i == numEditions - 1) {
                        editions.pop();
                        // We set the latest edition to NULL to accomplish the
                        // following: so that the mint/claim GENFT functionality
                        // will not mint any prior edition GENFTs.  All prior
                        // editions are not allowed to mint new GENFTs once they
                        // have been replaced by a newer edition.  Furthermore,
                        // user's can still mint a "claim"; they just have to
                        // wait until the edition is launched to get freebies :)
                        _latestEdition = address(0);
                        break;
                    }

                    editions[i] = editions[numEditions - 1];
                    editions.pop();
                } // end unchecked
            }
            unchecked { ++i; }
        } while(i < numEditions);

        // FINALLY: delete the edition's storage
        delete editionStorage[_edition];
        emit EditionExpelled(_edition);
    }

    /**
     * @dev set reserved amount for an edition (id in v1)
     * @dev called by only owner
     * @param _edition address for the edition contract
     * @param _reserved reserved data (max 216 bits)
    */
    function setReserved(address _edition, uint256 _reserved)
        external onlyGrantor
    {

        if (editionStorage[_edition].startTime == 0) {
            revert EEditionNotFound();
        }

        editionStorage[_edition].reserved = uint216(_reserved);
    }

    /***************************************************************************
     *
     *
     * ECOSYSTEM CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev Privileged function for Genius contracts that need to burn a GENFT.
     * @param account of the GENFT owner
     * @param id of the LATEST EDITION'S GENFT to burn
     *
     * Burning GENFTs to activate a GENFT's ability is super expensive because
     * there will always be the overhead of calling this Controller contract to
     * read the latest GENFT Edition address from storage.
     */
    function burnGenft(address account, uint256 id) external onlyGeniusContracts
    {
        IGenftAccess(_latestEdition).burn(account, id, 1);
    }

    /**
     * @dev Privileged function for Genius contracts that need to burn a GENFT.
     * @param account of the GENFT owner
     * @param ids for all of the LATEST EDITION'S GENFT to burn
     * @param amounts for each id that will be burned
     */
    function burnGenftBatch(
        address account,
        uint256[] calldata ids,
        uint256[] calldata amounts
    ) external onlyGeniusContracts {
        IGenftAccess(_latestEdition).burnBatch(account, ids, amounts);
    }

    /***************************************************************************
     *
     *
     * GENIUS EDITION NFT ABILITIES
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
     * @notice Extend the Advanced Miner's Promise beyond the blackout period
     * @param param is a struct of the Ability's parameters
     * @param genftId to burn as ability cost
     */
    function abilityExtendMiner(
        LibGenius.PackedAbilityExtendMiner memory param,
        uint256 genftId
    ) external {

        // STEP 1: phrase target and effect
        param.owner = msg.sender;
        (LibGenius.MinerStorage memory miner, uint256 originalPromise)
            = _v2miners.extendMiner(param);

        // STEP 2: Ability Rules
        //
        //  1. Since the blackout period is for the first 180 days of Mining,
        //      and because the minimum extra days cannot be less than 30 days,
        //      the `newDays` amount cannot be less than 180 + 30 (210) days.
        //
        if (param.newDays < 210 || param.newDays < miner.promiseDays + 30 ||
            param.newDays > 4444
        ) {
            revert EPromiseDays();
        }

        //  2. The miner must exist, still have its shares, and have NOT been
        //      Proof of Exodus.
        if (miner.promiseDays == 0 ||
            miner.state & MINER_SHARE_RELEASED != 0
// ||
//            miner.state & MINER_STATE_EXODUS != 0
        ) {
            revert EMinerNotActive();
        }

        //  3. Miner cannot be in the auction pool.  This way, people who are
        //      bidding on the auction do not get any surprises, such as a
        //      longer Promise Period than they have expected!
        if (miner.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        //  4. Policy must be Advanced!  Basic miners may try to "game" their
        //      Promise Period so that they can get their miner outside of the
        //      Blackout Period, which prevents them from ending early.
        if (miner.share & MINER_SHARE_POLICY == 0) {
            revert EBasicNotEligible();
        }

        // STEP 3: accept the ability cost
        _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
        emit AbilityExtendMiner(
            msg.sender,
            param.key,
            uint16(originalPromise),
            miner.promiseDays
        );
    }

    /**
     * @notice Cancels a Miner
     * @param minerKey of the owner's Miner
     * @param genftIds must be <= 2 IDs
     * @param amounts must be a sum of 2
     */
    function abilityCancelMiner(
        uint256 minerKey,
        uint256[] calldata genftIds,
        uint256[] calldata amounts
    ) external {
        // STEP 0: validate the amount of GENFTs being burn
        uint256 i;
        uint256 total;
        do {
            unchecked {
                total += amounts[i];
                ++i;
            }
        } while(i < amounts.length);

        if (total != 2) {
            revert EMustTotal2();
        }

        // STEP 1: phrase target and effect
        LibGenius.MinerStorage memory miner = _v2miners.cancelMiner(
            LibGenius.MinerOwnerKey({
                owner: msg.sender,
                key: uint24(minerKey),
                reserved: 0
            })
        );

        // STEP 2: Ability Rules
        //
        //  1. The miner must exist and have NOT been Proof of Exodus
        //
//        if (miner.state & MINER_STATE_EXODUS != 0 || miner.promiseDays == 0) {
        if (miner.promiseDays == 0) {
            revert EMinerNotActive();
        }

        //  2. Miner cannot be in the auction pool.  This way, people who are
        //      bidding on the auction do not get any surprises, such as having
        //      placed a bid on a Miner that ends up getting canceled!
        //
        if (miner.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        //  3. The Miner's creation (or new state) should not have been Guaranteed
        //      by the owner.  Remember: a guaranteed Miner is GUARANTEED to serve
        //      its promise days, which means that it is guaranteed to not cancel
        //      at any time.
        //
        //  4. The same is true for Credit Miners: Credit Miners cannot be canceled
        //      because their creation involved putting up liquidity for the Genius
        //      token.  It's too complicating to cancel it.  And we don't want to
        //      do all of that programming work.
        //
        if (miner.share & MINER_SHARE_CREDIT != 0 ||
            miner.state & MINER_STATE_GUARANTEED != 0
        ) {
            revert ECancelNotEligible();
        }

        //  5. The Miner has not started yet!
        //
        if (currentGeniusDay() >= miner.startDay) {
            revert EMinerAlreadyStarted();
        }

        // STEP 3: accept the ability cost
        if (amounts[0] == 2) {
            IGenftAccess(_latestEdition).burn(msg.sender, genftIds[0], 2);
        }
        else {
            _burnGenftBatch(msg.sender, genftIds, amounts);
        }

//        if (genftId1 == genftId2) {
//            // save some gas :)
//            IGenftAccess(_latestEdition).burn(msg.sender, genftId1, 2);
//        }
//        else {

        // FINALLY: log the ability result
        emit AbilityMinerCancel(
            msg.sender,
            uint24(minerKey),
            uint64(miner.genius),
            uint16(miner.promiseDays),
            unpackShareFlags(miner.share),
            uint88(miner.share & MINER_SHARE_MASK_AMOUNT)
        );
    }

    /**
     * @notice Upgrades the caller's Basic Miner to an Advanced Miner.  Reverts
     * if there is a problem.
     * @param minerKey of the owner's Miner
     * @param genftId to burn
     */
    function abilityUpgradeToAdvanced(uint256 minerKey, uint256 genftId) external {

        // STEP 1: phrase target and effect
        LibGenius.MinerStorage memory miner = _v2miners.upgradeToAdvanced(
            LibGenius.MinerOwnerKey({
                owner: msg.sender,
                key: uint24(minerKey),
                reserved: 0
            })
        );

        // STEP 2: Ability Rules
        //
        //  1. The Miner must exist
        //
        if (miner.promiseDays == 0) {
            // If they are upgrading an Exodus'd miner, then that's cool!  This
            // will net more benefit to the entire Genius economy.
            revert EMinerNotActive();
        }

        // - Upgrade can only happen before the miner starts!

        //  2. Miner cannot be in the auction pool.  This way, people who are
        //      bidding on the auction do not get any surprises, such as having
        //      placed a bid on a Miner that ends up getting canceled!
        //
        if (miner.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        //  3. Only Basic Miners are allowed!  This is checked within the Miners
        //      contract.
        //
        //  4. Upgrade can only happen before the miner starts!
        //
        if (currentGeniusDay() >= miner.startDay) {
            revert EMinerAlreadyStarted();
        }

        // STEP 3: accept the ability cost
        _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
        emit AbilityMinerUpgraded(
            msg.sender,
            uint24(minerKey),
            uint64(miner.genius),
            uint88(miner.share & MINER_SHARE_MASK_AMOUNT)
        );
    }

    /**
     * @notice Set Miner Comment
     * @param minerKey of the owner's Miner
     * @param genftId to burn as ability cost
     */
    function abilitySetComment(uint256 minerKey, uint256 genftId) external {
        // STEP 1: phrase target and effect
        _v2miners.setComment(
            LibGenius.MinerOwnerKey({
                owner: msg.sender,
                key: uint24(minerKey),
                reserved: 0
            })
        );

        // STEP 2: accept the ability cost
        _burnGenft(msg.sender, genftId);
    }

    /**
     * @notice Allows the user to change their Miner to a Guaranteed Miner
     * @param minerKey of the owner's Miner
     * @param genftId to burn as ability cost
     */
    function abilitySetGuaranteed(uint256 minerKey, uint256 genftId) external {


        // STEP 1: phrase target and effect
        LibGenius.MinerStorage memory miner
            = _v2miners.setGuaranteed(LibGenius.MinerOwnerKey({
                owner: msg.sender,
                key: uint24(minerKey),
                reserved: 0
            }));

        // STEP 2: Ability Rules
        //
        //  1. Miner must exist
        //
        if (miner.promiseDays == 0) {
            revert EMinerNotActive();
        }

        //  2. Miner cannot be in the auction pool.  Auctioned Miners are never
        //      allowed to have any of their properties changed.
        //
        if (miner.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        //  3. Miners with a Registered User or a Co-Owner are disallowed to use
        //      the Guaranteed flag because that will allow them to prevent
        //      transfers.  Guaranteed Miners are guaranteed to remain under the
        //      same account and not end early!
        //
        if (miner.state & MINER_STATE_RUACCESS != 0 ||
            miner.share & MINER_SHARE_COACCESS != 0
        ) {
            revert EOwnerExclusiveRequired();
        }

        // STEP 3: accept the ability cost
        _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
        emit AbilityMinerGuaranteed(msg.sender, uint24(minerKey));
    }

    /**
     * @notice When user opts to wait until later to set a Miner's trustee, the
     * user must use a GENFT to set that information later.
     * @param param with Trustee information
     * @param genftId to burn as ability cost
     */
    function abilitySetTrustee(
        LibGenius.PackedAbilitySetTrust calldata param,
        uint256 genftId
    ) external {
        // NOTE: This Ability is going out of the usual steps by necessity

        // STEP 1: Ability Rules
        //
        //  1. The Message Sender must be the owner
        //
        if (msg.sender == param.owner) {
            //  2. The Trustee and Beneficiary cannot be the owner!
            //
            if (msg.sender == param.trustee || msg.sender == param.beneficiary)
            {
                revert EInvalidTrustee();
            }
        }
        else {
            revert EUnauthorized();
        }

        // STEP 2: phrase target and effect
        _v2miners.setTrustee(param);

        // STEP 3: accept the ability cost
        //
        _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
        emit AbilitySetTrust(msg.sender, param.trustee, param.beneficiary,
            param.key, param.ruAccess);
    }

    /**
     * @notice Ability Template
     * @param minerKey of the owner's Miner
     * @param genftId to burn as ability cost
     */
    function abilityTemplate(uint256 minerKey, uint256 genftId) external {
        // STEP 1: phrase target and effect
        // e.g. _v2miners.function();

        // STEP 2: Ability Rules
        //
        //  1.
        //
        // e.g. if (miner.state & FLAG == 0) {

        // STEP 3: accept the ability cost
        // e.g. _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
        // e.g. emit Ability...
    }

    /**
     * @notice Summarize Genius Day for the reward payment
     * @param genftId to burn as ability cost
     */
    function abilitySummarizeDay(uint256 genftId) external {
        // STEP 1: phrase target and effect
        _v2calendar.makeGeniusSummary(
            LibGenius.PackedCalendarSummarize({
                mintNft: 0,
                summarizer: msg.sender,
                // Set to zero to grab the supply automatically (1 CCC)
                miningSupply: 0,
                // Set to zero to do all of the work possible.  So the more work
                // there is, the less GENFTs it will cost the user.  It only
                // costs 1 GENFT to do alllll of the work :)
                maxWork: 0,
                period: 1,
                // Set to zero to grab the supply automatically (1 CCC)
                reserveSupply: 0
            })
        );

        // STEP 2: accept the ability cost
        _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
    }

    /***************************************************************************
     *
     *
     * LATEST EDITION ONLY FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @notice Allows the latest GENFT to remove Claims to get gas rebates.
     * This will be very useful for expensive functions like minting from packs.
     * @dev Developer will need to consider the extra costs of the CCC.  DO NOT
     * WASTE GAS by passing an empty calldata array!
     * @param _account that owns the claims to be used for the gas rebate
     * @param _deadClaims that will be deleted for the gas rebate
     */
    function gasRebateLatestEdition(
        address _account,
        uint256[] calldata _deadClaims
    ) external {
        if (msg.sender == _latestEdition) {
            _deleteClaims(_account, _deadClaims);
        }
        else {
            // The developer should use {gasRebatePriorEdition}
            revert EUnauthorized();
        }
    }

    /**
     * @notice Allows a PRIOR GENFT contract to remove Claims to get gas
     * rebates.  This will be very useful for expensive functions like minting
     * from packs.
     * @dev Developer will need to consider the extra costs of the CCC.  DO NOT
     * WASTE GAS by passing an empty calldata array!
     * @param _account that owns the claims to be used for the gas rebate
     * @param _deadClaims that will be deleted for the gas rebate
     */
    function gasRebatePriorEdition(
        address _account,
        uint256[] calldata _deadClaims
    ) external {
        if (editionStorage[msg.sender].startTime == 0) {
            // Caller is not a prior edition contract
            revert EUnauthorized();
        }

        _deleteClaims(_account, _deadClaims);
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /**
     * @dev Mint's a Genius NFT that can later be claimed.  If the latest
     * edition is the NULL address, then this function is still permitted to add
     * Claims to the user's storage for a future time when there is a new and
     * active edition :)
     * @param _packed packed data
     * @return claim data about when their GENFT will be ready
     */
    function mintNft(PackedMintNft calldata _packed)
        external nonReentrant onlyGeniusContracts
        returns(ClaimStorage memory claim)
    {
        /**
        @dev we should order these by the most likely contract to call this function first for short circuiting.
        @dev alternatively having a router contract that handles the logic of which contract to call this function.
         */

        // ^-- I completely agree with this.


        if (_packed.salt == 0 || _packed.chances == 0) {
            revert DevInvalidMint();
        }

        // STEP 1: calculate the weight if necessary
        uint256 weight;

        // NOTE: weight may be 0 to disable modifying the mint chances by Genius
        // or Shares weight.
        if (_packed.weight != 0) {
            if (_packed.mode == MODE_GENIUS) {
                // Step 1: Get the Share Rate (cached)
                // Step 2: Convert the Genius amount to Shares.  Of course, this
                // is merely an estimate, and that is OK.  The Shares amount
                // is passed to the Calendar's Weighting system to get the
                // latest weight by Shares.
                // OR 1 prevents the `weight` from having 0, meaning that
                // the weight will not affect the chances.  A `weight` of 1
                // will successfully drag the weight down majorly.
                weight = _v2vault.geniusWeight(_packed.weight) | 1;
            }
            else if (_packed.mode == MODE_SHARES) {
                weight = _v2calendar.shareWeight(_packed.weight) | 1;
            }
            else {
                // For any other mode, we will just assume that the weight was
                // pre-calculated :)
                weight = _packed.weight;
            }
        }
        // Else: weight is already set to 0

        // STEP 2: create the claim
        unchecked {
            claim = ClaimStorage({
                // This claim will be ready in ~30 seconds (2 blocks from now)
                // for Ethereum.  For different chains that have shorter/longer
                // block target times, this time will of course be different :)
                readyBlock: uint40(block.number + GENFT_READY_BLOCKS),
                chances: _packed.chances,
                weight: uint32(weight),
                salt: _packed.salt
            });

            claimStorage[_packed.recipient].push(claim);
            emit GenftNewClaim(
                msg.sender,
                claimStorage[_packed.recipient].length - 1,
                claim.readyBlock
            );
        }
    }

    /**
     * @notice The DAPP must be aware of how many `_deadClaims` are passed since
     * too many `deadClaims` will result in wasted gas rebates.
     * @dev Checks a claim for a specific Claim index.  Also marks that index
     * as having been read previously.  This way, the end user can save gas when
     * they decide to use claimAllNfts() :D
     * @param _params includes the claim storage index and the flags to specify
     * the gas rebate policy for this claim.
     * @param _deadClaims are extra GENFT Claim storage indexes to delete for
     * the gas rebate.
     */
    function claimNft(
        LibGenius.PackedClaimNft calldata _params,
        uint256[] calldata _deadClaims
    )
        external oneClaimProcessPerBlock nonReentrant returns(uint256 genftId)
    {
        address latest = _latestEdition;
        if (latest == address(0)) {
            revert ENoEditionsAvailable();
        }

        // STEP 1: load and validate the claim
        ClaimStorage memory claim = claimStorage[msg.sender][_params.index];
        _validateClaim(claim, true);
        // STEP 2: update the last block that any NFT was claimed by the user
        lastClaimBlock[msg.sender] = block.number;

        // STEP 3: see if the user received a random GENFT! :)
        if (claim.readyBlock > block.number - 256) {
            genftId = _processClaimToMint(claim, latest, 0);

            // STEP 4: update the claim so it is not used again
            // If the user failed to mint an NFT :(  No event is logged!
            if (genftId == 0) {
                if (_params.flag == CLAIM_NFT_REBATE_ON_FAIL) {
                    delete claimStorage[msg.sender][_params.index];
                }
            }
            else {
                // The user succeeded in minting an NFT! :)
                emit GenftClaimed(msg.sender, genftId);
                if (_params.flag == CLAIM_NFT_REBATE_ON_SUCCESS) {
                    delete claimStorage[msg.sender][_params.index];
                }
                else {
                    // User opted to pay extra gas to update this storage record
                    // ...making it impossible to claim again =X
                    claimStorage[msg.sender][_params.index].chances = 0;
                }
            }
        }
        // Else the claim has expired :(
        else {
            // When the Claim's ready block is over 256 blocks ago, the claim
            // has expired and the user cannot mint an NFT :\  The best they can
            // do is save this Claim and use it for a gas rebate in the future.
            revert EClaimExpired();
        }

        // FINALLY: if there are dead claims to use for a gas refund, get to it!
        if (_deadClaims.length != 0) {
            uint256 i;
            do {
                delete claimStorage[msg.sender][_deadClaims[i]];
                unchecked { ++i; }
            } while (i < _deadClaims.length);
        }
    }

    /**
     * @dev Checks *all* available claim data and mints NFTs when lucky :)
     * @param _flag CLAIM_NFT_ flags to determine how to handle claim rebates
     * @param _indexes all of the claim IDs to check for NFT mint claiming
     * @param _deadClaims are the claims to use for gas rebate
     */
    function claimNftBatch(
        uint256 _flag,
        uint256[] calldata _indexes,
        uint256[] calldata _deadClaims
    )
        external oneClaimProcessPerBlock nonReentrant
        returns(uint256[] memory genftId)
    {
        address latest = _latestEdition;
        if (latest == address(0)) {
            revert ENoEditionsAvailable();
        }
        if (_indexes.length == 0) {
            revert DappNoIndex();
        }
        genftId = new uint256[](_indexes.length);

        lastClaimBlock[msg.sender] = block.number;

        // STEP 2: if there are no claims, then revert with the generic Claim(s)
        // Do(es) Not Exist error.
//        uint256 numClaims = claimStorage[msg.sender].length;
//        if (numClaims == 0) {
//            revert EClaimDoesNotExist();
//        }

        // `numGenfts` will be used to re-size the array of GENFT IDs that were
        // minted by the user's claims.  This saves gas when logging the array
        // of minted GENFTs.
        uint256 numGenfts;
        uint256 i;
        do {
            // STEP 3: load and validate the claim
            ClaimStorage memory claim = claimStorage[msg.sender][_indexes[i]];
            if (!_validateClaim(claim, false)) {
                unchecked { ++i; }
                continue;
            }

            // Ensure that the claim has not expired
            if (claim.readyBlock > block.number - 256) {
                // STEP 4: see if the user received a random GENFT! :)
                genftId[numGenfts] = _processClaimToMint(claim, latest, i);

                // Whether the user failed to mint an NFT, execute the user's
                // preference for gas rebates.
                if (genftId[numGenfts] == 0) {
                    if (_flag == CLAIM_NFT_REBATE_ON_FAIL) {
                        delete claimStorage[msg.sender][_indexes[i]];
                    }
                }
                else {
                    // The user succeeded in minting an NFT! :)
                    if (_flag == CLAIM_NFT_REBATE_ON_SUCCESS) {
                        delete claimStorage[msg.sender][_indexes[i]];
                    }
                    unchecked { ++numGenfts; }
                }
            }
            // Else it expired.  (Do nothing.)

            unchecked { ++i; }
        } while(i < _indexes.length);

        // NOTE: even if no claims were processed, the code below is all valid
        // and must execute for cleanup.

        // FINALLY: if there are dead claims to use for a gas refund, get to it!
        if (_deadClaims.length != 0) {
            i = 0;
            do {
                delete claimStorage[msg.sender][_deadClaims[i]];
                unchecked { ++i; }
            } while (i < _deadClaims.length);
        }

        if (numGenfts != genftId.length && numGenfts != 0) {
            uint256[] memory reportIds = new uint256[](numGenfts);
            assembly {
                mcopy(reportIds, genftId, numGenfts)
            }
            emit GenftClaimedBatch(msg.sender, reportIds);
        }
        else if (numGenfts != 0) {
            emit GenftClaimedBatch(msg.sender, genftId);
        }
        // No event will be logged if no GENFTs were minted
    }

//    /**
//     * @dev Handles the receipt of a single ERC1155 token type. This function is
//     * called at the end of a `safeTransferFrom` after the balance has been updated.
//     *
//     * NOTE: To accept the transfer, this must return
//     * `bytes4(keccak256("onERC1155Received(address,address,uint256,uint256,bytes)"))`
//     * (i.e. 0xf23a6e61, or its own function selector).
//     *
//     * @param operator The address which initiated the transfer (i.e. msg.sender)
//     * @param from The address which previously owned the token
//     * @param id The ID of the token being transferred
//     * @param value The amount of tokens being transferred
//     * @param data Additional data with no specified format
//     * @return `bytes4(keccak256("onERC1155Received(address,address,uint256,uint256,bytes)"))` if transfer is allowed
//     */

//    /**
//     * @dev Handles the receipt of a multiple ERC1155 token types. This function
//     * is called at the end of a `safeBatchTransferFrom` after the balances have
//     * been updated.
//     *
//     * NOTE: To accept the transfer(s), this must return
//     * `bytes4(keccak256("onERC1155BatchReceived(address,address,uint256[],uint256[],bytes)"))`
//     * (i.e. 0xbc197c81, or its own function selector).
//     *
//     * @param operator The address which initiated the batch transfer (i.e. msg.sender)
//     * @param from The address which previously owned the token
//     * @param ids An array containing ids of each token being transferred (order and length must match values array)
//     * @param values An array containing amounts of each token being transferred (order and length must match ids array)
//     * @param data Additional data with no specified format
//     * @return `bytes4(keccak256("onERC1155BatchReceived(address,address,uint256[],uint256[],bytes)"))` if transfer is allowed
//     */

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

    function _burnGenft(address account, uint256 id) internal {
        IGenftAccess(_latestEdition).burn(account, id, 1);
    }

    /**
     * @dev Burns a batch of the latest edition's GENFTs
     * @param account of the GENFT owner
     * @param ids for all of the LATEST EDITION'S GENFT to burn
     * @param amounts for each id that will be burned
     */
    function _burnGenftBatch(
        address account,
        uint256[] calldata ids,
        uint256[] calldata amounts
    ) internal {
        IGenftAccess(_latestEdition).burnBatch(account, ids, amounts);
    }

    /**
     * @notice Removes the `_account`'s ClaimStorage from storage
     * @param _account that owns the claims to be used for the gas rebate
     * @param _deadClaims that will be deleted for the gas rebate
     */
    function _deleteClaims(address _account, uint256[] calldata _deadClaims)
        internal
    {
        uint256 i;
        do {
            delete claimStorage[_account][_deadClaims[i]];
            unchecked { ++i; }
        } while (i < _deadClaims.length);
    }

    /**
     * @dev will revert one of the many errors if there is an issue with the
     * user's claim.  Will not revert or return false if the claim has expired.
     * @param claim to be examined and validated
     * @param die is set to 'true' if you want to revert when invalid
     * @return bool whether or not the claim is valid
     */
    function _validateClaim(ClaimStorage memory claim, bool die)
        internal view returns(bool)
    {
        // STEP 1: have we reached the block where this claim is ready?
        if (block.number < claim.readyBlock) {
            if (die) {
                revert EClaimNotReady();
            }
            else {
                return false;
            }
        }

        // STEP 2: if this claim does not exist, then `readyBlock` will be 0
        if (claim.readyBlock == 0) {
            if (die) {
                revert EClaimDoesNotExist();
            }
            else {
                return false;
            }
        }

        // STEP 3: has this claim already been claimed?
        if (claim.chances == 0) {
            if (die) {
                revert EAlreadyClaimed();
            }
            else {
                return false;
            }
        }

        return true;
    }

    /**
     * @dev Checks if the claim will mint a GENFT, returning the ID or 0 :)
     * Notice that this function assumes that the external functions did the
     * necessary data checks...
     * @param claim is the ClaimStorage data in memory
     * @param latestEdition cached from storage
     * @param salt is an extra number to add to the salt to support processing
     *        multiple claims.
     */
    function _processClaimToMint(
        ClaimStorage memory claim,
        address latestEdition,
        uint256 salt
    ) internal returns(uint256 genftId) {
        unchecked {
            // NOTE: overflow is acceptable due to how the salting is intended
            // to work--to simply be a different value.
            salt = salt == 0 ? claim.salt : claim.salt + salt;
        }

        // NOTE: the {_probability} and {_rand} functions will always receive
        // the block number that comes BEFORE the claim's `readyBlock`.  This
        // prevents the end user from calling the {claimNft} functions on the
        // exact block when the claim is ready and resulting in {blockhash} not
        // returning a blank hash due to the hash being unknown.
        unchecked {
        if (
            claim.chances == PHI_PRECISION ||
            _probability(msg.sender, claim.readyBlock - 1, claim.chances,
                claim.weight, salt)
        ) {
            // STEP 4: they did!  Mint it! :)  In regards to "unchecked",
            // the addition (below) intentionally overloads the salt value.
            genftId = IGenftAccess(latestEdition).mint(
                msg.sender,
                _rand(msg.sender, claim.readyBlock - 1, salt + PHI_NPOW_2),
                _rand(msg.sender, claim.readyBlock - 1, salt + PHI_NPOW_3)
            );
        }
        else {
            genftId = 0;
        }
        } // end unchecked
    }

/**
 * @dev Calculates a secure-ish random 256-bit number for GENFTs.  These are the
 * motivations and purposes behind each parameter to calculate the random
 * number:
 *
 *      *** THIS FUNCTIONALITY SHOULD NOT BE USED FOR HUGE FINANCIAL PRIZES ***
 *
 *      Any functionality that uses {rand} must recognize that the "prize" they
 *      win must have net benefit to the Genius ecosystem.
 *
 * 1. salt: each function that initially invokes the first {_probability} or
 *      {_rand} function will originate with its own unique `salt`.  This is to
 *      ensure that when multiple functions are called by the EOA within the
 *      same transaction, the EOA will have equally-random chances to yield a
 *      completely different GENFT.  The block timestamp is added to salt to
 *      make it more difficult for an end user to predict which GENFT they'll
 *      mint.
 * 2. timestamp: this is used as it is the only value that cannot be reasonably
 *      determined by computing.
 *
 * 3. blockhash: the only EOAs that can reasonably use this to their advantage
 *      are EOAs that run the function to summarize a Genius Calendar period.
 *      That is because these functions have a 100% chance to mint a GENFT.
 *      This allows them to merely "choose the GENFTs that they want".
 *
 *      In most cases, the EOA is prevented from "waiting for the right moment"
 *      to determine their best chances of random success because most Genius
 *      functionality has one of the following qualities:
 *
 *      a. It is a "first-come, first-to-benefit" function, e.g. the functions
 *          to claimAuction, releaseShares, etc.
 *      b. The function is necessary for "cleaning up" or updating Genius'
 *          environment, active shares, etc., and therefore, the EOA should be
 *          rewarded as they wish.
 *      c. The EOA had to have input something of value to the network, i.e.
 *          they had to put up a significant, non-dust amount of GENI capital,
 *          which ultimately benefitted the Genius end users.
 *      d. The reward is a Genius NFT.
 *
 *      Therefore, if it is worth it for the EOA to exert the positioning and
 *      effort to influence the block timestamp (a number that can reasonably
 *      be guessed or predicted), even though the success is not guaranteed,
 *      then the repeated action to guess correctly is a design to benefit the
 *      Genius end user and ecosystem.  Since the purpose of GENFTs is purely
 *      collectibles and *not* for significant financial value, it is perfectly
 *      acceptable for EOAs to "game" the possibilities of yielding the GENFT
 *      that they desire.
 *
 * 4. account: used so that different EOAs running the same GENFT minting
 *      functions within the same block will not generate the same GENFTs.
 *      Likewise, if different accounts are unpacking booster/ultimate packs
 *      within the same transaction, this will ensure that the end users do not
 *      unpack the same GENFTs.
 *
 * Finally, it should be noted that the GENFT controller prevents EOAs from
 * minting GENFTs with the same randomization salt or unpacking to mint multiple
 * GENFTs within the same block.  This is done to prevent the end user from
 * duplicating multiple copies of the same GENFTs.
 *
 * NOTE: `blockNumber` should be a block with an unknown hash, such as a block
 * in the future.  This way, the random number generator is truly random, since
 * no human being or computer can predict the entire block hash of a future
 * block.  Note that if you are using a hash for a block number that already
 * exists, any app has a high chance of guessing the random number correctly.
 * If the prior block number is used, then this number will be considered pseudo
 * random because there is no guarantee that any transaction will make it into
 * the next set of blocks, which gives apps a better likelihood of guessing the
 * block hash correctly.
 *
 * @param account address used to generate a random number
 *
 * @param salt  when multiple random numbers are necessary, this is used to add
 * some randomness.  This is important because within a single transaction, the
 * random number will be exactly the same without this `salt`.
 */
    function _rand(address account, uint256 blockNumber, uint256 salt)
        internal view returns(uint256 number)
    {
        // If the block number will not yield a value when passed to {blockhash}
        // then revert so the developer can fix their code!
        if (blockNumber == block.number || blockNumber < block.number - 255) {
            revert EBlockhashUnknown();
        }

        // This is unchecked because these operations will definitely overflow,
        // and they are intended to overflow :)
        unchecked {
            number = uint256(
                keccak256(abi.encodePacked(
                    salt,
                    blockhash(blockNumber),
                    account
                ))
            );
        }
    }

/**
 * @notice You tell the function the "probability" that something will happen,
 * and this function tells you if it happened :)
 *
 * @dev Before calling this function, we may as well do the following before
 * invoking this method:
 *
 *      // Skip checking the probability if the chances are already 100%
 *      if (chances == PHI_PRECISION || _probability(...
 *
 * @param account address used for the calculation.
 * @param blockNumber the block to fetch the hash.
 * @param chances The number of chances of successes if this function were
 * called the "total" number of times.
 * @param weight A number between 0 and 20,000.  This number will be divided
 * by 10**4 (the Premium Precision) and a value of 2 will double the probability
 * of the chances.  It is suggested to set the Premium "weight" of a Miner's
 * Genius (or Shares) to this value.
 * @param  salt The developer must anticipate that this function will be
 * called multiple times within a transaction, and therefore, this salt value
 * will make the "random" number different each time this function is invoked
 * within the same transaction.
 * @return  Whether the probability test was succcessful :)
 */
    function _probability(
        address account,
        uint256 blockNumber,
        uint256 chances,
        uint256 weight,
        uint256 salt
    ) internal view returns(bool) {
        // STEP 1: modify the chances based on weight, if specified.  A weight
        // of 0 will disable weighing the chances.

        if (weight != 0) {
            chances = chances * weight / PREMIUM_PRECISION;
            if (chances == 0) {
                return false;
            }
        }

        if (chances > PHI_PRECISION) {
            return true;
        }

        // NOTE: beyond this point, chances < total, and therefore, it is not
        // possible for chances to be equal to or greater than total, resulting
        // in an overflow.

        // STEP 2: Find a random number between 0 and the total.
    uint256 r = _rand(account, blockNumber, salt) % PHI_PRECISION;

        // STEP 3: Is the random number within the probability range of chance?
        // The minimum that (total - chances) will be is 1, so therefore, if the
        // random number is 0, then the return value will be false.  In the
        // situation where this is a "1 in X" chance, "random" must be 0 in
        // order for the logical expression (below) to be true.
        unchecked {
            return r >= PHI_PRECISION - chances;
        }
    }
}

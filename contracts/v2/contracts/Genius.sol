// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2025. All Rights Reserved.
pragma solidity 0.8.26;
// TODO: remove all of these imports that we do not need any more
// TODO: update all copyright years for all contracts
// TODO: Replace MerkleProof with Solady's version
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-ERC20Permit.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "./ERC1618/ERC1618.sol";
import "./Core.sol";
import "./LibGenius.sol";
import "./ERC1618/extensions/ERC1618Permit.sol";
// TODO V2: remove irrelevant console comments
//import "@openzeppelin/contracts/utils/Strings.sol";
//import "hardhat/console.sol";

/*******************************************************************************
 *
 * The Genius Token
 *
 * Official Dapp:
 * https://geni.app
 *
 * Community Website:
 * https://theGeniusToken.com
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

// TODO: version 1 errors -- consider using what's in LibGenius instead
error ErrorCannotReleaseShares();
error ErrorCannotReleaseAuctionedShares();
error ErrorNotLaunchedYet();
error NoClaimExists();
error CannotShutdown();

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

interface IGeniusV1 {
    function canClaim(address participant, uint256 amount, bytes32[] calldata proof) external view returns(bool);

// TODO: may not use these either...
    function oaGrantor() external returns(address);
    function oaBeneficiary() external returns(address);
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

contract Genius is GeniusCore, ERC1618, ERC1618Permit {
    constructor(
        address _grantors,
        address _treasury
    )
        ERC1618("Genius AI", "GENI")
        ERC1618Permit("Genius AI")
    {
        if (_grantors == NULL_ACCOUNT || _treasury == NULL_ACCOUNT) {
            revert ENullAddress();
        }

// TODO: remove when done with DEVELOPMENT_MODE
// NOTE: this will also be replaced when the Exodus actions are implemented
        if (DEVELOPMENT_MODE) {
            // NOTE: why is this even a problem?  what code fails as a result of
            // there being no exiled supply?  This should be documented, here,
            // so that we can 1) fix the issue, or 2) be aware that there will
            // be no issue once we launch to production :)
// TODO:
// I believe this is no-longer an issue, and we can remove it now :)
            _exile(NULL_ACCOUNT, 1000000000000000000);
        }

        _v1genius = IGeniusV1(V1_GENIUS_CONTRACT_TOKEN);
        // Grantor and Treasury will be set, explicitly
        grantors = _grantors;
        treasury = _treasury;

        _v2vault = IVaultAccess(GENIUS_CONTRACT_VAULT);
        _v2auctions = IAuctionsAccess(GENIUS_CONTRACT_AUCTIONS);
// TODO: we will likely need the following contracts, too:
//      - v2colAuction (collateral auction)
//      - v2rewards
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
// TODO: ^-- check that any of these are even still being used ;)

// TODO: update treasury / grantor cache in each connected contract
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
    IGeniusV1 internal immutable _v1genius;

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
    IVaultAccess internal immutable _v2vault;
// TODO: USE THIS
// This is not in use yet, but it will be for batch accounting.
    IAuctionsAccess internal immutable _v2auctions;
    ICalendarAccess internal immutable _v2calendar;

    /***************************************************************************
     *
     *
     * Event Logging
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs?
     *
     **************************************************************************/

    event SacrificeClaim(
        address claimant,
        // NOTE: this is the "helper"
        uint64 amount
    );

// TODO: Johnathan heads up!  these events were renamed.  Remove TODOs with your name on them
// once you have done them (and have Pull Request)
    event NewGrantor(address account);

// TODO: Johnathan heads up!  these events were renamed.  Remove TODOs with your name on them
// once you have done them (and have Pull Request)
    event NewTreasury(address account);

// TODO: update public documentation
    event ProofOfBenevolence(address owner, uint88 genius);

// TODO: DEVELOPMENT_MODE: remove this entire function {mintFree}
    function mintFree() external nonReentrant {
        if (DEVELOPMENT_MODE) {
            // Mints 12,987,555 GENI
            _mint(msg.sender, 12987555 * GENIUS_PRECISION);
        }
    }

// TODO: DEVELOPMENT_MODE: remove this entire function {mintFreeHuge}
// TODO: is this even being used???
    function mintFreeHuge() external nonReentrant {
        if (DEVELOPMENT_MODE) {
            // Mints 12,987,555 GENI
            _mint(msg.sender, (2**80-1));
        }
    }

    /***************************************************************************
     *
     * LEGACY
     * GENIUS V1 STATE DATA
     * --> These will all be deprecated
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

// TODO -- review use of NULL_ACCOUNT vs address(0)
// As both are used and it is unclear what is wanted
// Already declared in ERC1618:
//    address private constant NULL_ACCOUNT = address(0);

    // Genius v2
// TODO: we may need to have the oaGrantor and oaBeneficiary functions publicly
// available to fetch these values ;(
//
// TODO: enforce that the new grantor (or new treasury) accepts their new position
// this can prevent erroneously setting these values.  Since Genius does depend
// on some decision maker for certain items!
// functionality!
//
// NOTE: we *could* get rid of a Grantor, though... hmmm... explore whether that
// is a possibility...
    address public grantors;
    address public treasury;

    // Have these users claimed their sacrifice?  This is *only* the V2 claim
    // data.  All v1 claim data is still on _v1genius.
    mapping(address => bool) public claimed;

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

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @notice Forced Shutdown functionality when no reward will be distributed
     * @param miner storage data
     */
    function forceShutdownNoPremium(
        LibGenius.MinerStorage calldata miner
    ) external returns(uint256 normalSupply) {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

        // Handle Mining Supply accounting if shares had not been released for
        // this Miner.
        SupplyAccounting memory s = supply();
        normalSupply = s.normal;
        if (miner.share & MINER_SHARE_RELEASED == 0) {
            // Overflow not possible: the Miner's Genius is not newly minted and
            // therefore already had an overflow check.
// TODO: discuss
// When new tokens are minted, we are not checking the ENTIRE supply for overflow :|
// And technically, anything will overflow if it is greater than the 85/86-bit limit.
// How do we ensure there is never an overflow?  What is the greatest supply in the
// future?  (1000-year lifespan limit.)
            unchecked {
                s.mining -= miner.genius;
                s.exiled += miner.genius;
            }
            _saveSupply(s);
            emit Transfer(ERC1618_MINING_ACCOUNT, ERC1618_EXILED_ACCOUNT, miner.genius);
        }
    }

    /**
     * @notice Distributes the Forced Shutdown reward
     * @param caller account to be rewarded
     * @param callerIsOwner of the miner
     * @param premium amount of GENI to be distributed
     * @param miner storage structure data (LibGenius.Miner)
     *
     * https://lucid.app/lucidchart/340ad238-4ded-48f0-bb54-61e8f41ebd62/edit?beaconFlowId=0DF275B4EF0ED788&invitationId=inv_4ea42ee1-1eed-4cca-b435-88883d76b31f&page=0_0#
     */
    function distributeFsReward(
// TODO: optimization
// Clean up parameters for all that's necessary.  The goal is to have the
// function's parameter payload be as little memory as possible.
        address caller,
        bool callerIsOwner,
        uint256 premium,
        uint256 outstandingCredit,
        LibGenius.MinerStorage calldata miner
    ) external returns (uint256 normalSupply) {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

// TODO: gas optimization
// Is it possible to do less contract calls here? :(  I don't think
// there is a way since information MUST be grabbed from the contracts
// before calling this function :(  Is there a way to verify the values
// before actually grabbing them?  For example, instead of calling the
// contract from the beginning, we can allow the UI to pass the value.  When we
// finally go to the contract that has that value, then if the UI was wrong, we
// revert.  NOTE: if the value will be a "high traffic" item, then won't the UI-
// supplied value potentially be wrong?  And always revert?  Ouch :(
//
// NEW CCC POLICY!  Require the UI to pass certain contract values, and if any
// of those contract values determine to have been WRONG, then revert :D  This
// will prevent us from reading values BEFORE we need to :D  Fuck yea!

        // STEP 1: amount to distribute to other account balances
// if this is phase3 OR a credit miner...
        uint256 payReward;
        // If this is a credit miner or if Genius is in phase 3, then a payout
        // reward of GENI will be granted.
// TODO: gas optimization
// Can we grab any of this stuff without the extra calls?
        SupplyAccounting memory s = supply();
        if (callerIsOwner ||
            miner.share & MINER_SHARE_CREDIT != 0 ||
// TODO: gas optimization
// CCC Policy: force the UI to pass the outstanding credit value?
            s.normal < outstandingCredit
//            s.normal < _v2vault.outstandingCredit()
        ) {
            unchecked {
                payReward = premium * PHI_NPOW_1 / PHI_PRECISION;
            }
        }

        uint256 revenue;
        uint256 payTreasury;

        unchecked {
            revenue = (premium - payReward) * PHI_NPOW_1 / PHI_PRECISION;
            payTreasury = (premium - payReward) * PHI_NPOW_4 / PHI_PRECISION;
        }

        // STEP 2: Manage Genius Supply Accounting

        // Normal Supply:
        // --------------
        // The caller only receives GENI tokens if:
        //      - They are the owner of the Miner, OR
        //      - This is Phase 3.

        // Mining Supply:
        // --------------
        // The Miner's Genius is deducted from the Mining Supply.  This value is
        // only deducted if:
        //      - Shares of not already been released.  (Is the Mining contract
        //        doing the accounting for this?  I believe so!)

        // Exiled Supply:
        // --------------
        // Everything that is paid to the Caller and the Treasury will
        // ultimately come from the Exiled Supply.

        unchecked {
            s.normal += payReward + payTreasury;
            normalSupply = s.normal;
            // If the shares were NOT previously released, then ensure that the
            // Miner's Genius is removed from the Mining Supply.
            if (miner.share & MINER_SHARE_RELEASED == 0) {
                s.mining -= miner.genius;
                s.exiled += miner.genius;

// TODO: gas optimization
// Is it *really* required within the ecosystem that we do this? ;(  I guess so...
                emit Transfer(
// TODO: will be renamed to ERC1618_MINING_ACCOUNT
                    ERC1618_MINING_ACCOUNT,
                    ERC1618_EXILED_ACCOUNT,
                    miner.genius
                );
            }
// TODO: gas optimization
// Will gas be more optimized to save the calculation into memory? =X
            s.exiled -= payReward + payTreasury;
        }
// TODO: overflow note!  Prove there is no need to check for overflow =X
//        _checkOverflow(s);
        _saveSupply(s);

        // STEP 4: perform actual balance transfers

        // Pay the Caller
// TODO: move this up to the if condition for whether payReward is set :)
        unchecked {
            if (payReward != 0) {
                _balances[caller] += payReward;
            }
            emit Transfer(ERC1618_EXILED_ACCOUNT, caller, payReward);
        }

        // Pay the Miners their share of extra revenue
// TODO: CCC Policy
// Conditionally, we may be calling this contract twice within the Rewards
// {forcedShutdown} function!  To prevent this, use the CCC Policy to Read User,
// Write Verify (RUWV).

        // Genius Treasury Address--save gas and loadits address from storage!
        address _treasury;
        if (revenue != 0) {
            _v2calendar.forcedShutdownCleanup(revenue, miner);

            // Pay the Treasury -- save gas by loading its address from storage.
            if (payTreasury != 0) {
                _treasury = treasury;
                unchecked {
                    _balances[_treasury] += payTreasury;
                }
                emit Transfer(ERC1618_EXILED_ACCOUNT, _treasury, payTreasury);
            }
        }
    }

    // TODO -- consider updating _transfer to internal in ERC1618.sol and using that here
    //// as it has certain gates -- can't transfer to/from null/exile
    /**
     * @notice Allows Genius contracts to transfer GENI tokens without the need
     * of a permit or allowance.  Msg sender must be a permitted contract.
     */
    function permittedTransfer(address from, address to, uint256 amount)
        external
    {
        if (
            msg.sender != GENIUS_CONTRACT_VAULT
// TODO: add additional contracts here *ONLY* when they need access!!!
            //&& msg.sender != GENIUS_CONTRACT_VAULT
        ) {
            revert EUnauthorized();
        }

        // {_transfer} ensures that no amount is sent to/from the NULL, Mining,
        // and Exiled account.  No system accounts are allowed!  Contracts must
        // use a Genius contract function that uses the proper ERC1618 function.
// TODO: gas optimization
// It will be the responsibility of the calling privileged contract to do these
// checks.  Ensure that they are doing the following checks:
//      - amount != 0
//      - to != from
        _transfer(from, to, amount);
    }

    // TODO V2
    // Consider creating an Exodus Receiver contract.  This way, this contract
    // can receive an Exodus from future "accepted" contract.  The acceptable
    // receiver could be set by the Grantor at any time.  However, the Grantor
    // then becomes a problem...
    // ...perhaps the "acceptable" accounts is the list of accounts that the
    // end user had exodused FROM this contract to?
    //
    // for example, when someone exoduses to contract 0x2222, then we set the
    // mapping exoduses[0x2222][account] = true -- actually, this mapping should
    // have an array of all miner indexes that were exodused! and then, if
    // someone wants to exodus BACK to this contract from 0x2222, the Exodus
    // receiver will...
    //      1. check exoduses[0x2222][account] == a non-empty array?
    //      2. find miners (is there a way to do this?? if there is not a way to
    //         do this...then we must create one)) and re-enable those mienrs.
    //         as in, set exodus=false :) lots of security issues here...
    //         NOTE: this is important because remember...when EXODUS happens,
    //         the IQ-Shares are not burned.
    //      3. re-mint GENI.
    //
    // this may be useless, tho, considering if the new contract was "fucked up"
    // then the end user should just go to another one...?  then again, there
    // will be an initial issue with liquidity for all future contracts, so
    // therefore... we may want that backwards compatibility...

    /**
     * @dev Receives a Genius Exodus, thereby minting the upgraded token.
     */
    function exodus(address account, uint256 amount) external nonReentrant {
// TODO: consider NOT ALLOWING certain addresses to do this.  Such as the grantor
// and the treasury ;)
//
// NOOOOO this costs a lot :(  damn.  Oh well.  BETTER IDEA:  do not allow the
// grantor or the treasury to have the functionality to call 'exodus'.
//        if (msg.sender == grantor || msg.sender == treasury) {
//        }
// ^-- WAIT!  it's ok for treasury/grantor to do this ;)  This is the migration thing.

        if (msg.sender != GENIUS_CONTRACT_EXODUS) {
            revert EUnauthorized();
        }

// TODO: there will possibly be many functions calling this "mint" function, and
// if that is the case, then consider implementing an internal _mintGated which
// ONLY allows approved functions.  Then again, these functions should all be
// within their own internal function with their own gate and their own
// descriptive function name (and comment block) so that the public can be made
// aware of what's going on!  They're going to want an explanation.
        _mint(account, amount);
        // NOTE: since this is a Genius-to-Genius exodus, the msg.sender
        // contract will be responsible for emitting the event log.
    }

    /**
     * @dev Exodus Receiver for the Miner tokens -- This only comes from the
     * Miners Contract.
     */
//    function exodusMiners(address account, uint256 amount) external nonReentrant {
//        if (msg.sender != GENIUS_CONTRACT_MINERS) {
//            revert EUnauthorized();
//        }
//
//// TODO: implement a version of 'mint' that 'locks tokens directly'
////        _mintLocked(account, amount);
//    }

    /**
     * @dev only callable by Grantor, set oaBeneficiary address
     */
// TODO: Johnathan abi change
    function changeTreasury(address _treasury) external {
// TODO V2: perhaps all of the beneficiary and things should be part of a
// "Dao Controller" contract? instead of nft/Controller.sol, it will be:
//      an/VoteController.sol
//
// DAO should have President / Vice President, Treasury, and Technologist
//  -> technologist is expected to be the one to deploy contracts to extend
//  -> the Genius DAO?  These contracts can be the things that people vote
//  -> upon... cool :)

// TODO V2: this should only be changed if the beneficiary account is able to
// accept the change.  Therefore, this proves that the account is actually a
// real account.  I think in order for this to happen, there has to be proof
// that 1) it is an EOA, or 2) it is a contract with the proper functionality
// to spend native tokens, ERC20s, and ERC-1155's (GENFTs).
        if (_treasury == NULL_ACCOUNT) revert ENullAddress();
        if (msg.sender != grantors) revert EUnauthorized();
        treasury = _treasury;
        emit NewTreasury(_treasury);

// TODO: update treasury / grantor cache in each connected contract
    }

    /**
     * @dev only callable by Grantor, change Grantor
     */
// TODO: Johnathan abi change
    function changeGrantor(address _newGrantor) external {
        if (_newGrantor == NULL_ACCOUNT) revert ENullAddress();
        if (msg.sender != grantors) revert EUnauthorized();
        grantors = _newGrantor;
        emit NewGrantor(_newGrantor);

// TODO: update treasury / grantor cache in each connected contract
    }

    /**
     * @dev only callable by auction contract.  Mints Genius token.
     */
    function mint(address owner, uint256 amount) external {
// TODO: is this 'mint' function even called anymore?  If not, remove it.  But
// if so, consider refactoring it so the function call does not scare the shit
// out of paranoid, amateur "security analysts" :D
        if (msg.sender != GENIUS_CONTRACT_AUCTIONS) revert EUnauthorized();
        _mint(owner, amount);
    }

    /**
     * @dev only callable by stability pool, auction, miners, or hexodus.
     *      Burns Genius token.
     */
    function burn(address owner, uint256 amount) external {
// TODO: REMOVE THIS!!!  Considering that ERC1618 keeps an account of the burned
// supply as the Exiled Supply, there are likely no functions that actually want
// to burn the supply.  Except maybe the Collateral Vault... (check Genius v2
// accounting policies!)
//
// ^-- NO!  The CV needs to 'burn'.
//
// Here's a better "TODO" alternative...
//
// TODO: look through all 'privileged access' and remove contracts that are no-
// longer using the privileged access.
//
// TODO: for all privileged access, put the most likely (higher traffic) address
// checks first-most.
        if (
            msg.sender != GENIUS_CONTRACT_VAULT &&
            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_MINERS
        ) {
            revert EUnauthorized();
        }
        // TODO V2: so eh, this "burn" will reduce the totalSupply(); make sure
        // that the burnedSupply is increased for every function that calls the
        // Genius#burn functionality :)
        _burn(owner, amount);
    }

    function exile(address owner, uint256 amount) external {
// TODO: do not use address(v2miners) for any function gates!  instead,
// use the constant address itself.
        if (
            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_MINERS &&
            msg.sender != GENIUS_CONTRACT_GIFT_TOKEN
        ) {
            revert EUnauthorized();
        }
        _exile(owner, amount);
    }

    /**
     * @notice Permissible for certain contracts (Genius.sol for now) to move
     * tokens from the Mining Supply to the Exiled Supply.  This is only done
     * in concert with Rewards.sol's {releaseShares} for now.
     *
     * @dev ONLY USE THIS WHEN RELEASE SHARES PAYS NO RS PREMIUM!  This will
     * move the entire `value` to the exiled supply, and if there is any RS
     * Premium, then its accounting will be ignored with this function.
     *
     * Note: instead of calling the ERC1618 {_lockExiled}, we will trust the
     * Release Shares functionality and perform less checks to prevent any
     * overflow.
     */
    function miningToExiled(uint256 value) external {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

        SupplyAccounting memory s = supply();

        // Overflow not possible: the `value` comes from the Miner's Genius
        // and therefore it is not possible to overflow.
        unchecked {
            s.mining -= value;
            s.exiled += value;
        }

        _saveSupply(s);
        emit Transfer(ERC1618_MINING_ACCOUNT, ERC1618_EXILED_ACCOUNT, value);
    }


    /**
     * @dev Releases GENI tokens from the Vault.  May only be called from the
     * Vault contract.
     * @param receiver of the Net Genius
     * @param amount that the `receiver` will receive
     * @param premium is the amount of GENI that will be exiled from the Vault
     */
    function vaultRelease(address receiver, uint256 amount, uint256 premium)
        external
    {
// TODO: waiiiiittt... should this be protected from re-entrancy??
        if (msg.sender != GENIUS_CONTRACT_VAULT) {
            revert EUnauthorized();
        }

// TODO: gas optimization: these can be combined to reduce reads / updates ;x
// Also notice that != 0 is being done so we do not needless do a transfer.
        if (amount != 0) {
            _update(GENIUS_CONTRACT_VAULT, receiver, amount);
        }

        if (premium != 0) {
            _exile(GENIUS_CONTRACT_VAULT, premium);
        }
    }

// TODO: remove this.  Batched actions will simply be their own privileged
// (gated) contract function.

    /**
     * @dev Genius contract access to batch accounting entries.  Note: all
     * contracts that use this must emit their own ERC1618.Transfer logs.
     */
    function batch(
        AccountingEntry[] calldata journal,
        TransferEvent[] calldata txs
    ) external {
// TODO: yeaaaa should probably non reentrant this one... eh?  Imagine someone using the
// Auction contract to get back their tokens...lots of them =X
        if (msg.sender != GENIUS_CONTRACT_AUCTIONS) {
            revert EUnauthorized();
        }
        _batch(journal, txs);
    }

    function admit(address owner, uint256 amount) external {
        if (msg.sender != GENIUS_CONTRACT_AUCTIONS) {
            revert EUnauthorized();
        }
        _admit(owner, amount);
    }

    /**
     * @dev This is {_admit} except the `to` account will be the GENIUS_CONTRACT_MINERS
     */
    function mintShareToken(uint256 amount) external {
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }

        // STEP 1: check that account balances are sufficient
        SupplyAccounting memory s = supply();
        if (s.exiled < amount) {
            revert ERC1618ExiledSupplyInsufficient();
        }

        // STEP 2: transact and adjust accounting
        unchecked {
            s.exiled -= amount;
            s.mining += amount;
        }

        // FINALLY: save and log these accounting changes
        // Overflow not possible because no new supply is introduced.
        _saveSupply(s);
        emit Transfer(GENIUS_EXILED_ACCOUNT, GENIUS_CONTRACT_MINERS, amount);
    }

    /**
     * @dev transfers tokens FROM a user to the Genius Treasury
     */
// TODO: are there any security issues?  for example, can't anyone just call this
// function and automatically send someone's tokens to the treasury?  That'd suck :D
//
// Yea, should gate this for audited Genius contracts.  Any other security issues?
// ...why will anyone use this function???
// I guess it makes sense cause a CCC would be IERC(GeniusAddress).transfer -.-
    function transferToTreasury(address from, uint256 amount) external {
// TODO: does this need to be nonReentrant? o.O
// TODO: Miners contract is not using this yet...maybe Rewards contract will?
        if (msg.sender != GENIUS_CONTRACT_MINERS &&
            msg.sender != GENIUS_CONTRACT_VAULT
        ) {
            revert EUnauthorized();
        }

// TODO: make test case that shows this to succeed.  I'm not clear on who "message sender"
// is in this context... I believe it is the Miners contract, which means that
// 'transferFrom' will likely work incorrectly :(
//        transferFrom(from, treasury, amount);
        _update(from, treasury, amount);
    }

    function updateSupplyBySummary(
        address beneficiary,
        uint256 period,
        CalendarResults memory results
    ) external {
        if (msg.sender != GENIUS_CONTRACT_CALENDAR) {
            revert EUnauthorized();
        }

        _updateSupplyBySummary(beneficiary, period, results);
    }

    function admitBySummary(
        address beneficiary,
        uint256 period,
        uint256 numPeriods
// TODO: organization
//
// We have *tons* of Cross Contract Calls that require privileged access so that
// contracts can work with each other to accomplish a common goal.  Here are
// considerations to discuss so that the code can be more organized:
//
//      1. Genius could be a contract that "is" ./access/AB.sol
//      2. All files have interfaces that are exclusive to Contract A accessing
//          Contract B.  (AB.sol)
//      3. All functions within the contract have a modifier to ensure proper
//          privileged access.
    ) external {
        if (msg.sender != GENIUS_CONTRACT_CALENDAR) {
            revert EUnauthorized();
        }

        _admitBySummary(beneficiary, period, numPeriods);
    }

    /**
     * @dev The Rewards contract {releaseShares} access to Genius accounting
     *
     * @param minerOwner is the account that owns the Miner
     * @param minerKey is the owner's key to access the miner
     * @param minerGenius is the Miner's Genius
     * @param beneficiary account to receive the Release Shares premium
// TODO: responsibility of checking for non-zero needs to be done WITHIN this
// function and not outside of it!
     * @param rsFee IS ASSUMED TO BE NOT ZERO!  The calling function must
     * enforce this value for the Release Shares premium that will be sent to
     * the beneficiary.
     * @param premiumDays the amount of days to apply as a Premium for redeeming
     * @param credit is True if this is a Credit Miner
     *
     * @return netPremium will be different than `premium` if releasing the
     * shares for a Credit Miner results in less than `premium` Genius Credit
     * resulting from redeeming collateral (Genius Credit settlement).
     */
//     * @param token is the Miner's base mining token.  If it is not the Genius
//     * token itself, then it is the Genius Credit collateral token.
    function releaseSharesAccounting(
        address minerOwner,
        uint256 minerKey,
        uint256 minerGenius,
        address beneficiary,
        uint256 rsFee,
        uint256 premiumDays,
        bool credit
//        bool mintNft
//        address token
    ) external returns(uint256 netPremium) {
// TODO: make nonReentrant ?
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

        // Genius supply accounting states that the Miner's remaining Genius
        // must be temporarily exiled when the shares are released before the
        // Miner ends to collect its rewards.  Here are the necessary accounting
        // operations to make:
        //
        //  - unlock(msg.sender, rs premium)  --> Unlocked to the Beneficiary
        //  - lockExiled(genius - rs premium) --> Exiled because it may never
        //      enter the Normal supply in the future.  We just do not know!
        //
        // IF THIS IS A CREDIT MINER, the entirety of the Miner's Genius
        // (Credit) is burned.  It is not allowed to enter the Exiled Supply
        // because it is a virtual supply of GENI.
        //
// TODO: research:
        // The RS Premium on the Genius Credit, however, well... wtf do we do
        // with that???
        //
        // NOTE: if all Genius Credit was settled for the Miner's collateral,
        // the RS Premium will yield no collateral as a reward for the message
        // caller :( !  Oh well, those are the rules!  Pay attention!

        // STEP 1: build the accounting supply changes and prepare the Transfer
        // Event log data (if applicable).

        AccountingEntry memory entry;
        TransferEvent memory txf;
        entry.mining = -int88(int256(minerGenius));
// TODO: gas optimization
// Should we `if (rsFee != 0)` for whether or not we subtract?
        // Calculation will never be < 0 because `rsFee` is a fraction of
        // `minerGenius` and forced to be <= `minerGenius`.  See: LibGenius
        // function {rsFee}.
        entry.exiled = int88(int256(minerGenius - rsFee));

        // If this is a Credit Miner, use the Genius to redeem collateral
        if (credit) {
            // The Transfer event will be handled by Release Shares Redeem
            netPremium = _v2vault.releaseSharesRedeem(
                minerOwner, minerKey, beneficiary, rsFee, premiumDays);

//            netPremium = _v2vault.settleGeniusCredit(
//                LibGenius.PackedSettleGeniusCredit({
//                    beneficiary: beneficiary,
//                    genius: premium,
//                    token:
//                })
//            );

            // ERC1618.mining -= Miner.Genius
            // ERC1618.exiled += (Miner.Genius - rsFee)
            //
            // `rsFee` is not accounted for, because it is Genius Credit,
            // and Genius Credit is not allowed to ever possibly enter the
            // ERC1618 Normal Supply.
        }

        // Else this is not a Credit Miner, and we will pay GENI token to the
        // `beneficiary` account that called {releaseShares}.
        else {
            // ERC1618.mining -= Miner.Genius
            // ERC1618.exiled -= Miner.Genius - rsFee
            // ERC1618.normal += rsFee
// TODO: unit test
// Under this condition, does {_batch} properly address all accounting changes
// for 1 entry with multiple accounts?
            entry.account = beneficiary;
            entry.normal = int88(int256(rsFee));

// TODO: implementation
// If we are not logging Transfer(...) for the Mining -> Exiled supply, we need
// to do that here *before* the Transfer event logging the {beneficiary}'s pay!

            // Data used to log the Transfer event
            txf.from = ERC1618_EXILED_ACCOUNT;
            txf.to = beneficiary;
            txf.value = rsFee;
        }

        // STEP 2: Submit Supply Accounting changes
// TODO: gas optimization
// There has *got* to be a better way to do this...
        _batch(entry, txf);

// TODO: here, `premium` will be the net premium that was actually paid.  If
// this is a Credit Miner, then it's possible that the end user only gets a
// portion of the Genius as Collateral.
    }

    /**
     * @dev In regards to Miner End Payouts, all functions have noted the supply
     * accounting changes that must be made.  Note that if any Miner's released
     * shares resulted in an LEM Claim Reward being paid, the LEM Claim Reward
     * must be added to Net Genius (below) in order for the accounting to
     * balance.
     *
     * With these accounting changes, the following marks and definitions are as
     * follows:
     *
     *      (+) means a credit to this account.
     *      (-) means a debit from this account.
     *      (o) means that there is no change, no credit/debit, and the note is
     *          only here for illustrative purposes.
     *
     *      Genius: the Miner's Genius.
     *      Genius Premium: the Premium paid (from the Miner's Genius) in order
     *          to perform the Miner end function at the owner's desired time.
     *      Net Genius: the Miner's Genius minus the Genius Premium.
     *
     *      Rewards: the Miner's Rewards, not yet paid out.  If a Miner Share
     *          Beneficiary is specified, then these are always paid to the
     *          Beneficiary--even if the owner chooses the benevolence mode of
     *          ending their Miner.
     *      Rewards Premium: the Premium paid (from the Miner's Rewards) so that
     *          the Miner could end at the owner's desired time.
     *      Net Rewards: the Miner's unpaid Rewards minus the Rewards Premium.
     *
     *      Total Premium: the Genius Premium plus the Rewards Premium.  This is
     *          always paid to the Treasury.
     */

    /**
     * @dev Early End Mining (non-credit)
     * @param owner of the miner
     * @param benevolence means that the miner's owner will be donating their
     * Genius and Rewards to the crowd.  Note that if the owner has a rewards
     * beneficiary, the rewards are given to the Beneficiary instead of being
     * donated to the crowd.
     * @param miner is the final end-result data of the Miner
     * @param rs is a summary of the rewards earned and all premiums
     *
     * Genius Supply:
     *  -> (+) Net Genius to msg.sender (not benevolence)
     *  -> (+) Net Rewards to Reward Beneficiary OR msg.sender (not benevolence)
     *  -> (+) Total Premium for EEM is sent to the Treasury
     *
     * Mining Supply:
     *  -> (-) Genius
     *
     * Exiled Supply:
     *  -> (+) Genius Premium
     *  -> (-) Net Rewards
     *  -> (o) Rewards Premium
     *  -> (-) Total Premium for EEM
     *
     *
     */
// TODO: pack parameters
    function eePayout(
        address owner,
        uint16 benevolence,
        LibGenius.MinerEndResults calldata miner,
        LibGenius.RewardSummary calldata rs
    ) external {
// TODO: does this need to be nonReentrant?  maybe
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

// TODO: gas optimization:
// Put allllll of these transactions into batch transactions :D <3
// This will limit the number of reads/updates to storage.

// TODO: responsibly implement 'unchecked'

        // STEP 1: payout the Net Genius to the owner
        if (miner.data.genius - rs.premiumGenius != 0) {
            if (benevolence == 0) {
                // Payout goes to the owner -- Note that it is not possible in
                // the EEM mode for the Miner's shares to be released, and
                // therefore we do not need to check whether this has happened.
                _unlock(owner, miner.data.genius - rs.premiumGenius);
            }

            // EEM mode is Benevolence
            else {
// TODO: research:
// If we are doing POB on the Miner, does the entire Mining supply (Genius and
// Rewards) get distributed to the Revenue pool and Genius Treasury?
                _lockExiled(miner.data.genius - rs.premiumGenius);
            }
        } // End payout Net Genius

// TODO: implement:
// It will be super useful to have a function that takes the total reward premium
// and determines the Net Genius and Net Rewards to go to the owner!

        // STEP 2: payout the Net Rewards

// TODO: research, specs, and implementation:
// If there is a beneficiary, they will get all of the rewards.  Else the
// rewards will be distributed per the POB Mining specifications.
        if (rs.rewards - rs.premiumRewards != 0) {
            // Else if the EEM mode is NOT `benevolence`, then we pay the owner
            // of the miner.

            // If the EEM mode is NOT benevolence, then we will pay some real
            // account the Rewards.
            if (benevolence == 0) {
                // Who do we pay?  Pay the owner by default.
                if (miner.beneficiary == address(0)) {
                    _admit(owner, rs.rewards - rs.premiumRewards);
                }

                // Else: when a Miner's rewards beneficiary is specified, then
                // pay them the rewards instead.
                else {
                    _admit(miner.beneficiary, rs.rewards - rs.premiumRewards);
                }
            }

            // Else: no action is necessary, because when ending mode is POB,
            // no one will be paid the rewards.  In this situation, the rewards
            // just stay in the Exiled Supply.
        }
    }

    /**
     * @dev Early Rewards Access Payout
     * @param bene is the beneficiary of the Miner's Rewards
     * @param dist is the distribution amounts for the ERA rewards
     *
     * Genius Supply
     *  -> (+) Beneficiary: the Miner's Rewards beneficiary
     *  -> (+) Treasury
     *
     * Mining Supply
     *  -> (o) No Change
     *
     * Exiled Supply
     *  -> (-) Beneficiary
     *  -> (-) Treasury
     *  -> (o) Exiled Indefinitely
     *  -> (o) Extra Revenue
     */
// TODO: gas optimization -- is it better to pass 2 uint256s, or this calldata?
    function eraPayout(address bene, RewardsDist calldata dist) external {
// TODO: does not need a mutex for non reentrancy, right?
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

// TODO: gas optimization
// Combine this into 1 transaction so there will be 1 less storage update and
// any other efficiencies we discover.
        // STEP 1: payout GENI token
        _admit(bene, dist.reward);
        _admit(treasury, dist.treasury);

        // In regards to the token distribution's "extra revenue" and the tokens
        // that will remain in exile, there is no need to perform these
        // accounting transactions because the Rewards contract already performs
        // this by calling the Calendar contract.  Likewise, the `exile` amount
        // simply remains in the Exiled Supply.
    }

    /**
     * @dev Normal End Mining (non-credit)
     *
     * Genius Supply:
     *  -> (+) Genius to msg.sender
     *  -> (+) Rewards to the Rewards Beneficiary OR the msg.sender
     *
     * Mining Supply:
     *  -> (-) Genius
     *
     * Exiled Supply:
     *  -> (-) Rewards
     */
// TODO: pack parameters
    function nePayout(
        address owner,
        uint16 benevolence,
// NOICE, this fits perfect for packing into 1 slot :)
        uint80 rewards,
        LibGenius.MinerEndResults calldata miner
    ) external {
// TODO: does this need to be nonReentrant?  maybe
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

// TODO: gas optimization:
// Combine these transactions so that there are less reads/updates to storage.
// Perhaps ERC1618 can have a combined function?  {unlockAndAdmit} ?

// TODO: responsibly implement 'unchecked'

        // STEP 1: payout the Genius to the owner
        if (benevolence == 0) {
// TODO: research:
// This is the right thing to do only if the miner's shares were NOT RELEASED.
// I believe if the shares WERE released, then the Miner's Genius will already
// be in the Exiled Supply.
            if (miner.data.share & MINER_SHARE_RELEASED == 0) {
                _unlock(owner, miner.data.genius);
            }
            else {
                _admit(owner, miner.data.genius);
            }
        }

        // Else the ending mode is POB, and the Miner's Genius will go to the
        // Exiled Supply--if it is not already in the Exiled Supply from having
        // its shares released!
        else if (miner.data.share & MINER_SHARE_RELEASED == 0) {
            _lockExiled(miner.data.genius);
        }

        // STEP 2: payout the Miner's Rewards.  Note that it is possible that
        // the Miner had zero shares, and therefore, it is possible that the
        // Miner earned no rewards :(
        if (rewards != 0) {
            if (benevolence == 0) {
                // Pay the owner by default
                if (miner.beneficiary == address(0)) {
                    _admit(owner, rewards);
                }

                // Else: the Miner has a Rewards Beneficiary to receive the
                // Rewards.
                else {
                    _admit(miner.beneficiary, rewards);
                }
            }

            // Else: no action is necessary since the rewards are already in the
            // Exiled Supply.  The Mining rewards will remain there when the
            // ending mode is POB.
        }
    }

// TODO: IMPORTANT!!!!!  we need a way to communicate the new Miner Key for
// whenever a new miner is created.  Where/how do we communicate this?  Check...
// because if contracts make miners for themselves, they may want to assign a
// miner key to someone that is interacting with the contract.

    /**
     * @dev Late End Mining (non-credit)
     */
    function lePayout(
        address owner,
        uint16 benevolence,
        LibGenius.MinerEndResults calldata miner,
        LibGenius.RewardSummary calldata rs
    ) external {
// TODO: does this need to be nonReentrant?  maybe
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }
// TODO: ^-- can the contract byte code be lessened with a modifier?

// TODO: gas optimization:
// Put allllll of these transactions into batch transactions :D <3
// This will limit the number of reads/updates to storage.

// TODO: responsibly implement 'unchecked'

        // STEP 1: payout the Net Genius to the owner
        if (miner.data.genius - rs.premiumGenius != 0) {
            if (benevolence == 0) {
                // Payout goes to the owner

// TODO: research:
// This is the right thing to do only if the miner's shares were NOT RELEASED.
// I believe if the shares WERE released, then the Miner's Genius will already
// be in the Exiled Supply.
                if (miner.data.share & MINER_SHARE_RELEASED == 0) {
                    _unlock(owner, miner.data.genius - rs.premiumGenius);
                }
                else {
// TODO: verify that rs.premiumGenius includes the LEM Claim reward
// And is it proper to remove {_admit} the difference?  Seems right... but need
// to verify.
                    _admit(owner, miner.data.genius - rs.premiumGenius);
                }
            }

            // EEM mode is Benevolence
            else {
// TODO: research:
// If we are doing POB on the Miner, does the entire Mining supply (Genius and
// Rewards) get distributed to the Revenue pool and Genius Treasury?
//
// TODO: combine this 'if' into an 'else if', replacing the 'else' above
                if (miner.data.share & MINER_SHARE_RELEASED == 0) {
                    _lockExiled(miner.data.genius - rs.premiumGenius);
                }
                // Do nothing if the shares have already been released because
                // all Genius is already in the Exiled Supply.
            }
        } // End payout Net Genius

// TODO: implement:
// It will be super useful to have a function that takes the total reward premium
// and determines the Net Genius and Net Rewards to go to the owner!

        // STEP 2: payout the Net Rewards

// TODO: research, specs, and implementation:
// If there is a beneficiary, they will get all of the rewards.  Else the
// rewards will be distributed per the POB Mining specifications.
        if (rs.rewards - rs.premiumRewards != 0) {
            // Else if the EEM mode is NOT `benevolence`, then we pay the owner
            // of the miner.

            // If the EEM mode is NOT benevolence, then we will pay some real
            // account the Rewards.
            if (benevolence == 0) {
                // Who do we pay?  Pay the owner by default.
                if (miner.beneficiary == address(0)) {
                    _admit(owner, rs.rewards - rs.premiumRewards);
                }

                // Else: when a Miner's rewards beneficiary is specified, then
                // pay them the rewards instead.
                else {
                    _admit(miner.beneficiary, rs.rewards - rs.premiumRewards);
                }
            }

            // Else: no action is necessary, because when ending mode is POB,
            // no one will be paid the rewards.  In this situation, the rewards
            // just stay in the Exiled Supply.
        }

// TODO: research LEM distribution.  I believe Advanced Miners and others get a
// piece, and that must be implemented...
//
// HOWEVER, the RS Premium must be known if this has happened, or a data struct
// that includes the payouts to be distributed (minus the RS Premium).
    }

    /**
     * @dev In regards to Miner End *CREDIT* Payouts, all functions use the
     * same notations for the supply accounting changes that will be made.  Note
     * that if any Miner's released shares resulted in an LEM Claim Reward being
     * paid, the LEM Claim Reward must be added to Net Genius Genius (below) in
     * order for the accounting to balance.  Also remember that when Releasing
     * Shares on a Credit Miner does not result in Genius being paid to the
     * msg.sender, but instead it results in an attempt to settled Genius Credit
     * for the Miner's collateral held within the Vault.  The msg.sender may or
     * may not receive Genius Credit collateral tokens.
     *
     * With these necessary accounting changes, the following keys are reserved
     * and introduced only for Credit Miner endings:
     *
     *      Genius Credit: the Miner's Genius Credit.  This amount is always
     *          removed from the Vault's accounting when the Miner's Credit is
     *          cleared.
     *      Genius Credit Premium: this is the Genius to be paid, as a result
     *          of the Miner's Credit portion that has already been settled by
     *          the crowd, as a premium for ending late.
     *      Net Genius Credit: the Miner's Genius Credit minus the Genius Credit
     *          Premium.
     *
     *      Net Collateral: this is the portion of the Genius Credit that has
     *          not been settled by the crowd, and therefore, it will be sent
     *          back to the owner (minus the Settlement Premium).  Note that
     *          the owner will never receive their Gross Collateral back because
     *          once the Miner's Genius Credit is cleared, the Miner pays a
     *          premium for borrowing the Genius Credit.
     *
     * NOTE: Genius Credit is never "paid out".  Instead, the portion of the
     * Miner's Genius Credit settlement is paid in Genius token.  In this
     * context, "Genius Credit" means the portion of Genius Credit, in Genius,
     * that did not need to be settled to clear the Credit Miner's outstanding
     * credit.
     *
     * Likewise, the prior Rewards definitions refer to only Genius being paid
     * out.  Rewards are always paid in Genius token.
     *
     *      Total Premium: a portion of the Rewards Premium, only, that is paid
     *          to the Genius Treasury.  In other words, this is a Premium that
     *          only applies to the Genius (not Genius Credit) amount.  In
     *          regards to any Premium paid from the Collateral, that Premium
     *          will remain in the Vault and is automatically managed (by the
     *          Vault) to increase the price of GENI.
     */

    /**
     * @dev CREDIT Normal End Mining (non-credit)
     */
// TODO: pack parameters
    function neCreditPayout(
        address owner,
        uint16 benevolence,
        uint80 rewards,
        LibGenius.MinerEndResults calldata miner
    ) external {
// TODO: does this need to be nonReentrant?  maybe
// ^-- YES if ETH is being paid out.
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

// TODO: gas optimization:
// Combine these transactions so that there are less reads/updates to storage.
// Perhaps ERC1618 can have a combined function?  {unlockAndAdmit} ?

// TODO: responsibly implement 'unchecked'

        // STEP 1: return the Genius Credit to the Vault and calculate the
        // Net Genius to give to the owner.

// TODO: gas optimization:
// If *only* Genius calls clearGeniusCredit ... wait, nah, no, it's not.  But if
// possible, maybe it's OK for only Genius to call this function?  Actually yea
// that makes sense considering that we can lessen the CCCs by having Genius
// work intimately with 'clear genius credit'...

        // The amount of Genius Credit "returned" to the Vault.  Any amount of
        // the Genius Credit that was not returned to the Vault is permitted to
        // enter circulation as Genius token! :)

// TODO: research: it has not been determined yet whether netGenius will need
// the RS Reward removed from it.  Once this is determined, `netGenius` must be
// documented (via comment here) to clarify whether or not it includes the RS
// Premium.  Furthermore, the comment must also clarify whether or not the RS
// Premium needs to be removed from the `netGenius`.
//
// NOTE: this function is for "Normal Ending", and when this happens, it is not
// possible for there to be an RS Premium.
        uint256 netGenius;
        uint256 premiumGenius;
        uint256 treasuryGenius;

// TODO: gas optimization
// The accounting can definitely be "batched" here.

        unchecked {
// TODO: implement:
// We may want {clearGeniusCredit} to also return the settlement fee?  This is
// also applied to the netGenius, and that amount will go from the mining supply
// to the exiled supply.
//
// Also, it may be less calculations to simply calculate the GROSS Genius Credit
            // Remember: Genius Credit may never enter the Normal Supply.  This
            // credit will be burned.
            uint256 netGeniusCredit = _v2vault.clearGeniusCredit(
                PackedClearGeniusCredit({
                    owner: owner,
                    minerKey: miner.key,
// TODO: inspect
// We must ensure that 'benevolence' is exactly the value 1 instead of any other positive number.
                    benevolence: benevolence == 0 ? 0 : 1,
                    genius: miner.data.genius,
                    beneficiary: miner.beneficiary,
// TODO: gas optimization
// There may be an extra read of the "normal" supply here.
                    normalSupply: benevolence == 0 ? 0 : uint88(supply().normal),
                    unused: 0,
                    startDay: miner.data.startDay
                })
            );

// TODO: implement: we should remove the RS Premium from the netGenius!  There
// must be an overflow check without reverting.
// TODO: implement: RS Premium should also give a lil piece to the Treasury and
// Advanced Miners... ;x  Since those Advanced Miners did lose a piece ;x
            // All Genius Credit is returned to the Vault, and what is remaining
            // is the raw GENI tokens permitted to enter the Normal Supply.
            netGenius = miner.data.genius - netGeniusCredit;

// TODO: need comment proving that overflow is not possible

            // It's possible, but highly improbable, that the netGenius will
            // ever be zero.  This can only happen when no one redeemed the
            // Miner's collateral token.  Therefore, we will not perform this
            // logical check unless necessary to prevent an Overflow.
            // if (netGenius != 0) {
            uint256 premium
                = creditPremium(currentGeniusDay() - miner.data.startDay);

            // Note: if netGenius is < 20, then it is not possible for there to
            // be any premium, and we do not need to distribute the premium.
            if (netGenius > 19) {
// TODO: discuss: should the premium be based on the entire Genius Credit amount?
// probably not since {clearGeniusCredit} applies a premium only to the amount of
// Collateral that has been unlocked -- NOT to the entirety of the Genius Credit.
                premiumGenius = netGenius * premium / PHI_PRECISION;

                if (premiumGenius == 0) {
                    ++premiumGenius;
                    --netGenius;
                }
                else {
                    // STEP 2: Calculate the extra revenue to give to Advanced
                    // Miners and the Treasury's revenue.

                    // Overflow not possible: the `premiumGenius` is a portion
                    // of `netGenius`.
                    netGenius -= premiumGenius;

                    // Else if the premium is greater than 1:
                    // (This is the same as != 0 and != 1, and therefore this is
                    // used just to save the smallest pip of gas!)
                    if (premiumGenius != 1) {
// TODO: research:
// Consider 'revenue' being accounted for within the Genius contract instead of
// the Calendar contract?  Only if this reduces overall CCCs throughout the
// entire contract ecosystem.
                        // We do not need to store the extra revenue calculation
                        // into memory.  This value can just be added to the
                        // overall extra revenue, accounted by the Calendar.
                        // The remainder of the premium is the amount that will
                        // stay in the exiled supply, indefinitely.
                        _v2calendar.increaseRevenue(
                            premiumGenius * PHI_NPOW_1 / PHI_PRECISION);

                        if (premiumGenius > 6) {
                            treasuryGenius
                                = premiumGenius * PHI_NPOW_4 / PHI_PRECISION;
                        }
                    }
                }
            }
        } // end unchecked

        // STEP 3: handle Normal (or Exiled) Supply accounting
// TODO: gas optimization: the accounting can be simplified to prevent redundant
// reads and updates.  Ultimately, these are the accounting operations that we
// want to happen:

        // If the Genius (Credit) was *not* already Exiled due to a RS Premium
        // paid out for the Release of this Miner's Shares...
// TODO: replace 'true' with a conditional check to ensure no RS Premium was
// removed from the Genius Credit, which would result in the Miner's Genius
// Credit being in the Exiled Supply.
//
// WAIT!  It's probably better to just remove the RS Premium from the Mining
// Supply.

// TODO: gas optimization: perhaps it's better to simply perform these operations
// in the code above when the items are being calculated?  It may even become
// unnecessary to store the calculations into memory :D

// TODO: gas optimization: may not be possible to optimize gas since the extra
// operations to perform the logical checks may net 0 gas savings.
        // - `netGenius` to be paid to the owner.  Net Genius does not
        //   include the Premium amount that was used for holding the
        //   Credit since the day the Miner was created.
        //
        // - All Genius Credit (miner.data.genius) must be removed from the
        //   Mining Supply.
        //
        // - Premium (minus the amount that will go to the treasury) must be
        //   in the Exiled Supply.
        //
        // - treasuryGenius comes from the Premium, which was derived (and
        //   removed) from the netGenius amount.
        //
        // - All rewards are given to the end user -- from the Exiled Supply :)
        //   Because that's what Miners do: extract from the Exiled Supply.

        // Remove the entire Genius Credit from the Mining Supply, and the
        // owner's account will receive the `netGenius`.
// TODO: check accounting math :|

// TODO: research:
// When doing benevolence on Mining, do the tokens that WOULD have been received
// by the Miner owner all get burned?  Or are they redistributed?  Probably
// better for the ecosystem that they're redistributed!

        // With the Benevolence ending mode, the only supply that will get into
        // the Normal Supply is the Treasury's revenue.
        if (benevolence == 0) {
// TODO: gas optimization: is it better to have the more probable condition in
// the beginning of the if/else ?   Or is it better to have the condition that
// refrains from negating the condition?  (e.g. using !, !=, etc.)
            if (netGenius == 0) {
// TODO: inspecet this
// _burnMining should only happen if the shares were not released.
                _burnMining(miner.data.genius);
            }
            else {
                _unlock(owner, netGenius);
                unchecked {
                    _burnMining(miner.data.genius - netGenius);
                }
            }

            if (rewards != 0) {
                _admit(
                    miner.beneficiary == address(0) ? owner
                        : miner.beneficiary,
                    rewards
                );
            }
        }
        else {
            _burnMining(miner.data.genius);
            // No need to pay the Miner's Rewards -- they will remain in the
            // Exiled Supply.
        }

// TODO: check if premiumGenius and/or treasuryGenius is zero -- because we won't do this
// stuff if it's zero.
        if (treasuryGenius == 0) {
// TODO: gas optimization:
// It is probably better to do this operation once the math is calculated (above)
            if (premiumGenius != 0) {
                _exile(address(0), premiumGenius);
            }
        }
        else {
            // When `treasuryGenius` > 0, it's not possible for the Premium to
            // be 0.
            _exile(address(0), premiumGenius - treasuryGenius);
            // We are 'minting' because the premium amount of GENI was
            // burned with {_burnMining}.
            _mint(treasury, treasuryGenius);
        }
    }

    /**
     * @dev CREDIT Late End Mining (non-credit)
     */
    function leCreditPayout(
        address owner,
        uint16 benevolence,
        LibGenius.MinerEndResults calldata miner,
        LibGenius.RewardSummary calldata rs
    ) external {
// TODO: does this need to be nonReentrant?  maybe
// ^-- YES if ETH is being paid out.
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

// TODO: review this code for accuracy once all TODOs are handled for the
// neCreditPayout.

        // STEP 1: return the Genius Credit to the Vault and calculate the
        // Net Genius to give to the owner.

        // The amount of Genius Credit "returned" to the Vault.  Any amount of
        // the Genius Credit that was not returned to the Vault is permitted to
        // enter circulation as Genius token! :)

// TODO: research: it has not been determined yet whether netGenius will need
// the RS Reward removed from it.  Once this is determined, `netGenius` must be
// documented (via comment here) to clarify whether or not it includes the RS
// Premium.  Furthermore, the comment must also clarify whether or not the RS
// Premium needs to be removed from the `netGenius`.
        uint256 netGenius;
        // These are the Premiums for holding Genius Credit -- they are
        // different Premiums from those calculated for the Miner's Reward
        // Summary.
        uint256 premiumGeniusCredit;
        uint256 treasuryGeniusCredit;

        unchecked {
// TODO: implement:
// We may want {clearGeniusCredit} to also return the settlement fee?  This is
// also applied to the netGenius, and that amount will go from the mining supply
// to the exiled supply.
//
// Also, it may be less calculations to simply calculate the GROSS Genius Credit
            // Remember: Genius Credit may never enter the Normal Supply.  This
            // credit will be burned.
            uint256 netGeniusCredit = _v2vault.clearGeniusCredit(
                PackedClearGeniusCredit({
                    owner: owner,
                    minerKey: miner.key,
// TODO: inspect
// We must ensure that 'benevolence' is exactly the value 1 instead of any other positive number.
                    benevolence: benevolence == 0 ? 0 : 1,
                    genius: miner.data.genius,
                    beneficiary: miner.beneficiary,
// TODO: gas optimization
// There may be an extra read of the "normal" supply here.
                    normalSupply: benevolence == 0 ? 0 : uint88(supply().normal),
                    unused: 0,
                    startDay: miner.data.startDay
                })
            );

// TODO: implement: we should remove the RS Premium from the netGenius!  There
// must be an overflow check without reverting.
// TODO: implement: RS Premium should also give a lil piece to the Treasury and
// Advanced Miners... ;x  Since those Advanced Miners did lose a piece ;x
            // All Genius Credit is returned to the Vault, and what is remaining
            // is the raw GENI tokens permitted to enter the Normal Supply.

// TODO: we need to prove this calculation
            // Overflow not possible because _min() constrains the value to be
            // no larger than the Miner's Genius (Credit).
            netGenius = miner.data.genius - _min(
                miner.data.genius,
                netGeniusCredit + miner.rsPremium
            );
// TODO: ^-- the math may be easier for accounting to not include the RS Premium

            // For LEM, it's much more probable that the `netGenius` can be 0.
            // It is worth the logical check.
            if (netGenius != 0) {
                // `premium` will be stored in PHI_PRECISION
// TODO: need comment proving that overflow is not possible
                uint256 premium
                    = creditPremium(currentGeniusDay() - miner.data.startDay);

                // Note: if `netGenius` is < 20, then it is not possible for
                // there to be any premium, and we do not need to distribute the
                // premium.
                if (netGenius > 19) {
                    premiumGeniusCredit = netGenius * premium / PHI_PRECISION;

                    if (premiumGeniusCredit == 0) {
                        ++premiumGeniusCredit;
                        --netGenius;
                    }
                    else {
                        // STEP 2: Calculate the extra revenue to give to
                        // Advanced Miners and the Treasury's revenue.

                        // Overflow not possible: the `premiumGenius` is a
                        // portion of `netGenius`.
                        netGenius -= premiumGeniusCredit;

                        // Else if the premium is greater than 1:
                        // (This is the same as != 0 and != 1, and therefore
                        // this is used just to save the smallest pip of gas!)
                        if (premiumGeniusCredit != 1) {
                            _v2calendar.increaseRevenue(premiumGeniusCredit
                                * PHI_NPOW_1 / PHI_PRECISION);

                            if (premiumGeniusCredit > 6) {
                                treasuryGeniusCredit = premiumGeniusCredit
                                    * PHI_NPOW_4 / PHI_PRECISION;
                            }
                        }
                    }
                }
            }
        } // end unchecked

        // STEP 3: handle Normal (or Exiled) Supply accounting

        // If the Genius (Credit) was *not* already Exiled due to a RS Premium
        // paid out for the Release of this Miner's Shares...
//        if (miner.rsFee == 0) {
// TODO: gas optimization: may not be possible to optimize gas since the extra
// operations to perform the logical checks may net 0 gas savings.

        // - `netGenius` to be paid to the owner.  Net Genius does not include
        //   the Premium amount that was used for holding the Credit since the
        //   day the Miner was created.
        //
        // - All Genius Credit (miner.data.genius) must be removed from the
        //   Mining Supply.
        //
        // - Premium (minus the amount that will go to the treasury) must be in
        //   the Exiled Supply.
        //
        // - treasuryGenius comes from the Premium, which was derived (and
        //   removed) from the netGenius amount.

        // Remove the entire Genius Credit from the Mining Supply, and the
        // owner's account will receive the `netGenius`.
// TODO: check accounting math :|

        // STEP 1: handle the Net Genius
        if (benevolence == 0) {
// TODO: update all NEM and LEM code: the Mining Supply will always remain in
// the Mining Supply -- Release Shares will not move Mining -> Exiled.
//
// ^-- And because of this, we may be able to merge the "End Mining" payout
// functions?
            if (netGenius == 0) {
                _burnMining(miner.data.genius);
            }
            else {
                _unlock(owner, netGenius);
                unchecked {
                    _lockExiled(miner.data.genius - netGenius);
                }
            }

            // Payout the rewards to the proper receiver
            // NOTE: 'rewards' and 'premiumRewards' could be 0
// TODO: gas optimization: do we bother to ignore the subtraction if premiumRewards is 0?
// TODO: research:
// Is it possible for the Credit Premium to be charged to the rewards?  I don't
// think so, but I also don't know the answer!  This is important because if
// this is true, then we will need to remove some value from the Rewards.
            if (rs.premiumRewards == 0) {
                if (rs.rewards != 0) {
                    _admit(
                        miner.beneficiary == address(0) ? owner
                            : miner.beneficiary,
                        rs.rewards
                    );
                }
            }
            else {
                // When `rs.premiumRewards` is > 0, it's not possible for
                // the Miner's Rewards to be 0.
                unchecked {
                    _admit(
                        miner.beneficiary == address(0) ? owner
                            : miner.beneficiary,
                        // Overflow not possible: `premiumRewards` is a
                        // fraction of the Miner's Rewards.
                        rs.rewards - rs.premiumRewards
                    );
                }
            }
        }

        // Else this Miner was ended benevolently, and all Net Genius and Net
        // Premium will be burned.
        else {
            // PART A: Miner Genius accounting
            if (netGenius == 0) {
                _burnMining(miner.data.genius);
            }
            else {
                _burnMining(netGenius);
                unchecked {
                    _lockExiled(miner.data.genius - netGenius);
                }
            }

            // PART B: Miner Rewards accounting -- no (trans)action necessary
            // because the rewards will remain in the Exiled Supply.
// TODO: implement: also for NEM Benevolence we will pay the beneficiary if a
// Miner Rewards Beneficiary is specified.
            if (miner.beneficiary != address(0)) {
                unchecked {
                    _admit(miner.beneficiary, rs.rewards - rs.premiumRewards);
                }
            }
        }

        // PART C: Treasury Revenue (next scope after this condition)
        if (treasuryGeniusCredit == 0) {
            if (premiumGeniusCredit != 0) {
                _exile(address(0), premiumGeniusCredit);
            }
        }
        else {
            // When `treasuryGenius` > 0, it's not possible for the Premium to
            // be 0.
            _exile(address(0), premiumGeniusCredit - treasuryGeniusCredit);
            // We are 'minting' because the premium amount of GENI was
            // burned with {_burnMining}.
            _mint(treasury, treasuryGeniusCredit);
        }
// TODO: ^-- the above can be much more DRY !
    }

    /***************************************************************************
     *
     *
     * EXTERNAL VIEWS only for the UI (not internal, not public)
     *
     *
     **************************************************************************/

    /**
     * @dev Market price of Genius relative to the token parameter
     */

// TODO: move the market methods to ERC1618

    /**
     * @dev The Price of GENI relative to the `token`.  If the Genius token is
     * passed as the `token`, then the value will be 1.
     */
    function price(address token) public view override returns(uint256) {
        if (token == GENIUS_CONTRACT_TOKEN) {
            // No need to ask the Vault for the token's price
            return 1;
        }
        return _v2vault.price(token);
    }

    /**
     * @dev Market Cap -- Price * Total Supply
     */
    function marketcap(address token)
        external view override returns(uint256)
    {
// TODO: test that this is giving us the proper value that we want
// TODO: maybe do not do 'unchecked' since this will likely only be a view that is not
// used within any Genius contracts?  If these market insights functions are not used
// within any contracts, then:
//
// 1. They should definitely be 'external'
// 2. Sure, let's use unchecked
        unchecked {
            return price(token) * totalSupply();
        }
    }

    /**
     * @dev The Fully-Diluted Market Cap -- Price * Max Supply
     */
    function fdmc(address token) external view override returns(uint256) {
        unchecked {
            return price(token) * maxSupply();
        }
    }

    /**
     * @dev The Total Locked Value -- Price * Mining Supply
     *
     * As simple as the equation is, calculating this is extremely complex;
     * however, the calculations (which involved the Genius Vault issued credit
     * and outstanding credit) can be drastically simplified by using the Mining
     * Supply :)
     */
    function tvl(address token) external view override returns(uint256) {
        unchecked {
            return price(token) * supply().mining;
        }
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

// TODO: research contracts using this function so we can avoid those contracts
// unnecessarily having multiple CCCs.
    function virtualSupply() public view override returns(uint256) {
        return _v2vault.virtualSupply();
    }

    /**
     * @dev Let's the world know if Genius is in Phase 3
     */
    function phase3() external view returns(bool) {
        SupplyAccounting memory s = supply();
        return s.normal < _v2vault.virtualSupply();
    }

    /**
     * @dev Claims for initial GENI distribution
     * @param participant is the sacrifice participant that can claim
     * @param amount claimant's amount of GENI to distribute
     * @param proof  array of hashes up the merkleTree
     * @param mintNft  The EOA's preference of whether or not to spend gas for
     *                 the chance of minting an NFT.
     */
    function claimGenius(
        address participant,
        uint256 amount,
        bytes32[] calldata proof,
        bool mintNft
    ) external nonReentrant {
        // STEP 1: use the pre-exodus Genius contract to claim sacrifice tokens
        if (currentGeniusDay() < EXODUS_DEADLINE_DAY) {
            revert EWaitUntilDeadline();
        }

        // STEP 2: on or after the exodus deadline, users may only claim Genius
        // if they had not claimed their Genius on the pre-exodus contract AND
        // they haven't claimed their Genius on v2.
        if (
            !canClaim(participant, amount, proof) &&
            !_v1genius.canClaim(participant, amount, proof)
        ) {
            revert NoClaimExists();
        }

        // STEP 3: they will now claim their Genius!
        claimed[participant] = true;
        if (mintNft) {
// TODO: test that this guarantees a mint (100% probability)
            _v2nftController.mintNft(PackedMintNft({
                recipient: participant,
                chances: uint96(PHI_PRECISION),
                mode: 0,
                weight: 0,
                salt: 1
            }));
        }

// TODO: need test cases for this new implementation of {claimGenius}
        if (participant == msg.sender) {
//            ERC20(address(this)).transfer(participant, amount);
            _mint(participant, amount);
            emit LibGenius.ClaimGenius(participant, uint64(amount));
            return;
        }

        // the msg.sender will receive 100 GENI, and the remainder goes to the
        // lazy owner of the claim :)
//        ERC20(address(this)).transfer(msg.sender, 100000000000);
        _mint(msg.sender, 100000000000);
        unchecked {
//            ERC20(address(this)).transfer(participant, amount - 100000000000);
            _mint(participant, amount - 100000000000);
        }

        emit LibGenius.ClaimGenius(participant, uint64(amount));
    }

// TODO -- params not implemented.
// TODO -- callbackContract not (really) implemented.
// TODO V2: removed 'settleCollateral' parameter, and this will only be added
// back if it is determined necessary for potential future features.  At the
// worst case scenario, a settleCollateral address can be packed into the params
// parameter for the callback contract.
//   * @param  settleCollateral  the token in the stability pool to settle debt.

    /**
     * @dev    External facing, burns supply specified by sender.
     * @param  tokenAmount  the amount of tokens from the user's wallet that
     *         will be used benevolently.
     * @param  callbackContract callback contract, pass address(0) if there is
     *         no callback.
     * @param  mintNft  If true, the end user has a chance of minting an NFT.
     */
//     * @param  params  extra parameters that the caller wants to send to the
//     *         callback contract--the receiver.
    function proofOfBenevolence(
        uint256 tokenAmount,
// TODO V2: removed
//        address settleCollateral,
        address callbackContract,
// TODO: implement
// Pass the parameters so people can use them.  How about array of bytes?  That
// way any app can use any amount of params...
//        uint256 params,
        bool mintNft
    ) external nonReentrant {
// TODO: gas optimization
// We do not need the mutex, do we?  Actually yea, we probably do if there is
// a callback... maybe...?  If the callback is a problem, which it probably is,
// then maybe have an internal nonReentrant?
// TODO: implement
// Make another version of this external function that is nonReentrant (for the
// callback contract).
        _proofOfBenevolence(tokenAmount, mintNft);//settleCollateral, mintNft);
        if (callbackContract == address(0)) {
            return;
        }

        // TODO V2:
        // the spaces need to be removed, because this "callback" contract is
        // unable to be executed.
//        (bool success,) = callbackContract.call(
// TODO V2: all of these bytes and characters make this pretty expensive... how
// about we just make and call the interface? -.-

// TODO: USE AN INTERFACE!!!  This will be removed for now... and the _v2premium
// contract is deprecated.  (Use the Calendar contract.)
//            abi.encodeWithSignature(
//                // TODO V2: Spaces removed after the commas
//                "benevolence(address,uint256,uint256,uint256)",
//                msg.sender, tokenAmount,
//                _v2premium.minerWeight(tokenAmount), params
//                // TODO V2: here's a copy of the old parameters
//                //"benevolence(address, address, uint256, uint256)",
//                //msg.sender, settleCollateral, tokenAmount, _v2premium.minerWeight(tokenAmount)
//                // TODO V2: do we still want to specify the 'settleCollateral'?
//                // Can the POB also be a way to send collateral to the receiver?
//            )
//        );
//        if (!success) {
//            revert EInvalidBenevolenceContract();
//        }
    }

// TODO V2: update this implementation (and the above implementation) to use an
// internal function that handles calling the Benevolence Callback contract.

// TODO: if we have time, allow us to "claimToken" on any Genius contract -.-
// Implement on the GeniusCore.lib level.  It's ridiculous how much value people
// send to contracts!!!  Of course, this functionality must be overridden on the
// Collateral Vault so that the Grantor may only take collateral tokens that do
// not 'exist' as a CV managed token.
//
// Likewise, GENI token on other contracts, which are expected to utilize a GENI
// balance within the contract, should also not allow the Grantor to claim those
// tokens.


// TODO: implement this into the Mining contract (if we can)
// ...because this function require that the user already HAS a miner (or that the
// user is creating their miner for the first time and will have a miner soon...)

//    /**
//     * @dev Mining Calculations
//     */
//// TODO: consider packing these parameters... because gas research shows it saves gas when the UI packs these.
//// period will be 1, 10, 100, or 1000. (16 bit)
//// max days is 24 bits
//// if it's better on gas for mintNft to be uint8 versus bool, then reimplement to do uint8
//    function miningCalculations(uint256 period, uint256 maxWork, bool mintNft) external nonReentrant {
//        // STEP 1: user must own a Miner
//// TODO: require the user to have a miner?  if so, required the minerKey as a parameter
//
//        // STEP 2: Prepare summarizer parameters
//        PackedCalendarSummarize memory packed = PackedCalendarSummarize({
//            mintNft: mintNft ? 1 : 0,
//// do we actually need to know or set the summarizer? ;x
////      Yes.  GENFT Minter needs it.
//            summarizer: msg.sender,
//            // The Genius Supply accounts will be provided only if the miner
//            // will perform calculations for single day summaries.
//            miningSupply: 0,
//            maxWork: uint16(maxWork),
//            period: uint16(period),
//            entireSupply: 0
//// IDEA: also pass other values from other contracts.  if these values do not exist,
//// then let's take it as a hint that the Calendar contract needs to grab these values
//// themselves :D
//        });
//
//        // STEP 3: execute the calculations to create the summary(ies).  We will
//        // calculate the mining rewards for the end user during this Step.
//        if (period == 1) {
//            // STEP 3A: the single-day summary calculations need to know the
//            // Genius Supply information as well as Mining Shares.
//            SupplyAccounting memory s = supply();
//// TODO: it appears that we do not need the mining nor exiled supply for these
//// summarizations, and therefore, we will see how the compilation results when we
//// remove them :)
////            packed.miningSupply = uint88(s.mining);
////            packed.exiledSupply = uint88(s.exiled);
//            packed.entireSupply = calculateReserveSupply(s);
//            _updateSupplyBySummary(msg.sender, period,
//                _v2calendar.miningCalculations(packed));
//        }
//        else {
//            _admitBySummary(msg.sender, period,
//                _v2calendar.makeGeniusSummary(packed));
//        }
//    }

// TODO: we may not need this function because it appears that summarization
// calculations only need to know the reserve supply.  Aka, the "ENTIRE" supply.
//    function exiledAndReserveSupply()
//        external view returns(uint88 exiledSupply, uint88 entireSupply)
//    {
//        SupplyAccounting memory s = supply();
//        exiledSupply = uint88(s.exiled);
//        entireSupply = _entireSupply(s);
//    }

// TODO V2: required to support Miners contract ability to upgrade a miner

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /**
     * @dev helper for validating if an address has GENI to claim
     * @return true if claimant has not already claimed and the data is valid, false otherwise
     */
    function canClaim(
        address participant,
        uint256 amount,
        bytes32[] calldata proof
    ) public view returns (bool) {
        bytes32 node = keccak256(abi.encodePacked(participant, amount));
        return
            !claimed[participant] &&
// TODO: use Solady's stuff ;D
// TODO: since `proof` is calldata, use verifyCalldata instead -- it'll use less
// gas! :)
            MerkleProof.verify(proof, MERKLE_ROOT, node);
    }

    /**
     * @dev Adds the entirety of GENI from the account to be extra revenue for
     * Advanced Miners.
     */
    function addRevenue(uint256 amount) external nonReentrant {
// TODO: do we even need to worry about reentrancy?
        // Exile the tokens so miners can extract them
        _exile(msg.sender, amount);
        _v2calendar.increaseRevenue(amount);
    }

// TODO: make an EXTERNAL batch function for merchant use

// TODO: gas optimization: make a separate function that does not update the
// exiled supply.  Only the SINGLE DAY SUMMARY functions need to do this, and
// the other functions can simply {_admin}.
    function _updateSupplyBySummary(
        address beneficiary,
        uint256 period,
        CalendarResults memory results
    ) internal {
// TODO: should we give this function a less ambiguous name to indicate that the
// Genius supply is updating for a single day summary?
        if (period != 1) {
            revert DevInvalidPeriod(period);
        }

        // TODO -- confirm we want NULL_ACCOUNT here, as someone removed the definition of NULL_ACCOUNT
        /// replacing NULL_ACCOUNT in this file only
        _exile(NULL_ACCOUNT, results.minted);
        _admit(beneficiary, results.numPeriods * SUMMARY_REWARD_1_DAY);

// TODO: gas optimization: if it's possible to implement the pseudo code, below,
// then we can reduce 1 update storage operation.  The {_exile} and {_admin}
// calls can do this, instead:
//
// YES!  Of course it is possible.  There is plenty of contract space and this
// contract has direct access to the ERC1618 abstract.  Therefore, we should do
// more complex accounting to save the extra read/write.  However, we should
// also experiment to see if the 'refactored' version (the one that prevents the
// extra read/write to storage) actually does save gas or not :)

//        // Update accounting -- may need to grab this from the ERC1618 interface
//        int88 totalReward = results.numPeriods * SUMMARY_REWARD_1_DAY;
//        int88 totalExiled = int88(results.minted - totalReward);
//
//        AccountingEntry[] memory journal = new AccountingEntry[](2);
//        journal[0] = AccountingEntry({
//            account: NULL_ACCOUNT,
//            genius: 0,
//            mining: 0,
//            exiled: totalExiled,
//            none: -totalExiled
//        });
//        txs[0] = TransferEvent({
//            from: NULL_ACCOUNT,
//            to: GENIUS_EXILED_ACCOUNT,
//            value: totalExiled
//        });
//
//        journal[1] = AccountingEntry({
//            account: GENIUS_EXILED_ACCOUNT,
//            genius: totalReward,
//            mining: 0,
//            exiled: -totalReward,
//            none: 0
//        });
//        txs[1] = TransferEvent({
//            from: NULL_ACCOUNT,
//            to: GENIUS_EXILED_ACCOUNT,
//            value: totalExiled
//        });
//// TODO: test cases to ensure this 'accounting entry' method does our math right :D
//// ...and does the transfer events correctly <3
//
//// TODO: gas optimization: does this '_batch' method really save gas versus simply
//// calling the {_exile} and {_admit} functions?
//        _batch(journal, txs);

        // Does {_exile} emit the Transfer log when minting to exile?  If so:
//        emit Transfer(NULL_ACCOUNT, GENIUS_EXILED_ACCOUNT, results.minted);
//        emit Transfer(GENIUS_EXILED_ACCOUNT, beneficiary, results.numPeriods * SUMMARY_REWARD_1_DAY);
        // ^-- but wait!  I do not believe we are able to access the Transfer log declaraction
        // from within Genius... are we?

// ^-- HOWEVER, {_exile} and {_admit} do very important overflow checks.  We will
// want to include those in the implementation, too.
    }

    function _admitBySummary(
        address beneficiary,
        uint256 period,
        uint256 numPeriods
    ) internal {
        uint256 miningRewards;

// TODO: the summary rewards can be made to guarantee profit.  How?  Do this:
//
// 1: reimburse the end user's gas in GENI by a factor of 2 *and* give them the
//    default summary reward in addition?
//
// 2: be aware of exactly how much gas summarization needs.
//
// 3: determine the price of GENI relative to ETH (use the 'price' function)
//    NOTE: this function will become more expensive because there will be an
//    extra CCC and another read from storage to determine this price.
//
//    ALSO NOTE: it's possible to skip the CCC if the end user is issuing
//    Genius Credit and has already hit the Vault contract before running into
//    this contract...
//
// 4: calculate the amount of GENI to receive so that it is "profitable" for the
// Miner to summarize the period.  A limit should be specified so that the Miner
// cannot receive more than X% of the entire daily revenue's inflation.
//
// Additional facts pertinent to this possible implementation:
//      - The minimum daily inflation is 27,660,276.6 GENI
//      - 10,000 GENI (for every day) is 0.03% of the supply
//      - 100,000 GENI (for every 10 days) is 0.3% of the supply
//      - 1,000,000 GENI (for every 1,000 days) is 3% of the supply
//
// Perhaps an acceptable "max" can be 4.236% ? :D
// And for the 1,000th day, the maximum "max" can be 7.236%
// (The maximum gas reimbursement with GENI will be 4.236%, and the actual
// mining reward will be another 3%)

        if (period == 10) {
            miningRewards = numPeriods * SUMMARY_REWARD_10_DAYS;
        }
        else if (period == 100) {
            miningRewards = numPeriods * SUMMARY_REWARD_100_DAYS;
        }
        else if (period == 1000) {
            miningRewards = numPeriods * SUMMARY_REWARD_1000_DAYS;
        }
        else {
            revert DevInvalidPeriod(period);
        }

        _admit(beneficiary, miningRewards);
    }

// TODO V2: required to support Miners contract ability to upgrade a miner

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

    /**
     * @dev  Internal function for the proof of benevolence, burns supply
     * specified by sender.
     * @param  tokenAmount  the amount of tokens from the user's wallet that
     * will be used benevolently.
     * @param  mintNft  If true, the end user has a chance of minting an NFT.
     */
    function _proofOfBenevolence(
        uint256 tokenAmount,
// TODO V2: removed settleCollateral
        //address settleCollateral,
        bool mintNft
    ) internal {
        if (mintNft) {
// TODO: redo all {mintNft}
            _v2nftController.mintNft(PackedMintNft({
                recipient: msg.sender,
                chances: uint96(PHI_DIV_100),
// TODO: look at all of these items.  MODE_PRECALC should not be used any more
// because it will be problematic.  I propose 2 other modes be created:
//      - CALC_GENIUS -- takes the 'weight' as the token amount and calculates
//          the Genius weight.
//      - CALC_SHARES -- takes the 'weight' as the share amount and calculates
//          the Share weight.
                mode: MODE_PRECALC,
                weight: uint88(tokenAmount),
                salt: 123000
            }));
        }

// TODO: gas optimizations

        unchecked {
        // distribute the tokens benevolently
// TODO: why not just * PHI_NPOW_1 / PHI_PRECISION ?  makes more sense the more ya work on these numbers :D
        uint256 toAdv = tokenAmount * PHI_PRECISION / PHI;
        uint256 burnedIndefinitely = tokenAmount * PHI_NPOW_3 / PHI_PRECISION;
        uint256 toOa = tokenAmount - toAdv - burnedIndefinitely;

// TODO: simplify accounting!  This is the GENI contract, and it can do things
// as manually as it wants! :)

        // NOTE: if the settle collateral is the GENI token itself, then POB
        // will not settle Stability Pool debt.  Instead, it will redistribute
        // and burn the EOA's tokens according to the same tokenomics of
        // redistributing mining penalties.
        //
        // OR: if the settle collateral is not a collateral in the stability
        // pool that can be settled, then also do not attempt to settle.
// TODO V2: removed settleCollateral ability for now
//        if (settleCollateral == address(_v2genius) ||
//            !_v2vault.existingCollaterals(settleCollateral))
//        {
            // STEP 1: Increase Daily Penalties so that Advanced Miners will
            // receive the burned tokens.
// TODO: check that this function is accepting Genius :)
            _v2calendar.increaseRevenue(toAdv);
//        }
//        else {
//            // STEP 0: settle as much debt with toAdv as possible.  Record the
//            // amount that didn't get settled, because we will distribute that
//            // amount back to the advanced miners.
//
//            // TODO V2: I believe this will only work for the native token;
//            // however, the native token will be burned instead of remaining in
//            // the collateral pool.  This is an inefficiency, and therefore it
//            // is a missed opportunity for better tokenomics.  The native token
//            // needs to remain in the collateral pool.  Check out the notes in
//            // the comments of the pobSettleGeniusDebt function.
//            //
//            // For other ERC20s, another contract must receive the ERC20 and
//            // then forward the ERC20 to the Stability Pool contract so that the
//            // collateral released pumps the Public Settlement Rate.
//            uint256 unsettled = toAdv - _v2vault.pobSettleGeniusDebt(
//                settleCollateral, toAdv);
//
//            // NOTE: the Settle Genius Debt functionality will not burn the
//            // Genius that is used for settlement because the Settle function
//            // does not burn Genius when it is called by Genius or Miners--this
//            // contract.
//
//            // STEP 1: For the amount that did not get settled, distribute that
//            // to advanced miners.
//            _v2calendar.incDailyPenalties(unsettled);
//        }

// TODO V2: this is still 2 external contract calls :|  implement a batch for these 2!

        // STEP 2: Burn toAdv and burnedIndefinitely amount.
        _exile(msg.sender, toAdv + burnedIndefinitely);


// TODO: exile replaces burn / increaseBurnedSupply
//        _v2genius.burn(msg.sender, toAdv + burnedIndefinitely);
//        _v2calendar.increaseBurnedSupply(toAdv + burnedIndefinitely);

        // FINALLY: Send the OA Beneficiary their portion.
//        _v2genius.transferToTreasury(msg.sender, toOa);
        _update(msg.sender, treasury, toOa);


//        IERC20(address(_v2genius)).transferFrom(msg.sender,
//            _v2genius.treasury(), toOa);

// TODO V2: removed settleCollateral
        //emit ProofOfBenevolence(msg.sender, settleCollateral, tokenAmount);
        emit ProofOfBenevolence(msg.sender, uint88(tokenAmount));
        } // end unchecked
    }
}

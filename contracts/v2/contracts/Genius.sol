// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
import "./Core.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-ERC20Permit.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "./ERC1618/ERC1618.sol";
import "./ERC1618/extensions/ERC1618Permit.sol";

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
        address _grantor,
        address _treasury
    ) ERC1618("Genius AI", "GENI") ERC1618Permit("Genius AI") {
        if (_grantor == address(0) || _treasury == address(0)) {
            revert ENullAddress();
        }

        if (DEVELOPMENT_MODE) {
            // NOTE: why is this even a problem?  what code fails as a result of
            // there being no exiled supply?  This should be documented, here,
            // so that we can 1) fix the issue, or 2) be aware that there will
            // be no issue once we launch to production :)
            _exile(address(0), 1000000000000000000);
        }

        _v1genius = IGeniusV1(V1_GENIUS_CONTRACT_TOKEN);
//        grantor = _grantor;
//        treasury = _treasury;

//        grantor = _v1genius.oaGrantor();
//        treasury = _v1genius.oaBeneficiary();
        grantor = IGeniusV1(V1_GENIUS_CONTRACT_TOKEN).oaGrantor();
        treasury = IGeniusV1(V1_GENIUS_CONTRACT_TOKEN).oaBeneficiary();

        _v2vault = IVaultAccess(GENIUS_CONTRACT_VAULT);
//        _v2auctions = IAuctionsAccess(GENIUS_CONTRACT_AUCTIONS);
//      - v2colAuction (collateral auction)
//      - v2rewards
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);


    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
    IGeniusV1 internal immutable _v1genius;

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
    IVaultAccess internal immutable _v2vault;
//    IAuctionAccess internal immutable _v2auctions;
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

    event NewGrantor(address account);

    event NewTreasury(address account);


    event ProofOfBenevolence(address owner, uint88 genius);

    function mintFree() external nonReentrant {
        if (DEVELOPMENT_MODE) {
            // Mints 12,987,555 GENI
            _mint(msg.sender, 12987555 * GENIUS_PRECISION);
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

    // Genius v2

    address public grantor;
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
            unchecked {
                s.mining -= miner.genius;
                s.exiled += miner.genius;
            }
            _saveSupply(s);
            emit Transfer(MINING_ACCOUNT, EXILED_ACCOUNT, miner.genius);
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
        address caller,
        bool callerIsOwner,
        uint256 premium,
        uint256 outstandingCredit,
        LibGenius.MinerStorage calldata miner
    ) external returns (uint256 normalSupply) {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }


        // STEP 1: amount to distribute to other account balances
// if this is phase3 OR a credit miner...
        uint256 payReward;
        // If this is a credit miner or if Genius is in phase 3, then a payout
        // reward of GENI will be granted.
        SupplyAccounting memory s = supply();
        if (callerIsOwner ||
            miner.share & MINER_SHARE_CREDIT != 0 ||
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

                emit Transfer(
                    MINING_ACCOUNT,
                    ERC1618_EXILED_ACCOUNT,
                    miner.genius
                );
            }
            s.exiled -= payReward + payTreasury;
        }
        _saveSupply(s);

        // STEP 4: perform actual balance transfers

        // Pay the Caller
        unchecked {
            if (payReward != 0) {
                _balances[caller] += payReward;
            }
            emit Transfer(ERC1618_EXILED_ACCOUNT, caller, payReward);
        }

        // Pay the Miners their share of extra revenue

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

    /**
     * @notice Allows Genius contracts to transfer GENI tokens without the need
     * of a permit or allowance.  Msg sender must be a permitted contract.
     */
    function permittedTransfer(address from, address to, uint256 amount)
        external
    {
        if (
            msg.sender != GENIUS_CONTRACT_VAULT
            //&& msg.sender != GENIUS_CONTRACT_VAULT
        ) {
            revert EUnauthorized();
        }

        // {_transfer} ensures that no amount is sent to/from the NULL, Mining,
        // and Exiled account.  No system accounts are allowed!  Contracts must
        // use a Genius contract function that uses the proper ERC1618 function.
        _transfer(from, to, amount);
    }

    /**
     * @dev Receives a Genius Exodus, thereby minting the upgraded token.
     */
    function exodus(address account, uint256 amount) external nonReentrant {

        if (msg.sender != GENIUS_CONTRACT_EXODUS) {
            revert EUnauthorized();
        }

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

    /**
     * @dev only callable by Grantor, set oaBeneficiary address
     */
    function changeTreasury(address _treasury) external {

        if (_treasury == address(0)) revert ENullAddress();
        if (msg.sender != grantor) revert EUnauthorized();
        treasury = _treasury;
        emit NewTreasury(_treasury);

    }

    /**
     * @dev only callable by Grantor, change Grantor
     */
    function changeGrantor(address _newGrantor) external {
        if (_newGrantor == address(0)) revert ENullAddress();
        if (msg.sender != grantor) revert EUnauthorized();
        grantor = _newGrantor;
        emit NewGrantor(_newGrantor);

    }

    function exile(address owner, uint256 amount) external {
        if (
            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_MINERS &&
            msg.sender != GENIUS_CONTRACT_GIFT_TOKEN &&
            msg.sender != GENIUS_CONTRACT_VAULT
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
        emit Transfer(MINING_ACCOUNT, EXILED_ACCOUNT, value);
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
        if (msg.sender != GENIUS_CONTRACT_VAULT) {
            revert EUnauthorized();
        }

        if (amount != 0) {
            _update(GENIUS_CONTRACT_VAULT, receiver, amount);
        }

        if (premium != 0) {
            _exile(GENIUS_CONTRACT_VAULT, premium);
        }
    }


    /**
     * @dev Genius contract access to batch accounting entries.  Note: all
     * contracts that use this must emit their own ERC1618.Transfer logs.
     */
    function batch(
        AccountingEntry[] calldata journal,
        TransferEvent[] calldata txs
    ) external {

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
     * @dev This is {_admit} except the `to` account will be the MINING_ACCOUNT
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
        emit Transfer(EXILED_ACCOUNT, MINING_ACCOUNT, amount);
    }

    /**
     * @dev transfers tokens FROM a user to the Genius Treasury
     */


    function transferToTreasury(address from, uint256 amount) external {
        if (msg.sender != GENIUS_CONTRACT_MINERS &&
            msg.sender != GENIUS_CONTRACT_VAULT
        ) {
            revert EUnauthorized();
        }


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


        // STEP 1: build the accounting supply changes and prepare the Transfer
        // Event log data (if applicable).

        AccountingEntry memory entry;
        TransferEvent memory txf;
        entry.mining = -int88(int256(minerGenius));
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
            entry.account = beneficiary;
            entry.normal = int88(int256(rsFee));


            // Data used to log the Transfer event
            txf.from = EXILED_ACCOUNT;
            txf.to = beneficiary;
            txf.value = rsFee;
        }

        // STEP 2: Submit Supply Accounting changes
        _batch(entry, txf);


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
    function eePayout(
        address owner,
        uint16 benevolence,
        LibGenius.MinerEndResults calldata miner,
        LibGenius.RewardSummary calldata rs
    ) external {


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
                _lockExiled(miner.data.genius - rs.premiumGenius);
            }
        } // End payout Net Genius

        // STEP 2: payout the Net Rewards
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
    function eraPayout(address bene, RewardsDist calldata dist) external {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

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
    function nePayout(
        address owner,
        uint16 benevolence,
        uint80 rewards,
        LibGenius.MinerEndResults calldata miner
    ) external {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }


        // STEP 1: payout the Genius to the owner
        if (benevolence == 0) {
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

    /**
     * @dev Late End Mining (non-credit)
     */
    function lePayout(
        address owner,
        uint16 benevolence,
        LibGenius.MinerEndResults calldata miner,
        LibGenius.RewardSummary calldata rs
    ) external {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

        // STEP 1: payout the Net Genius to the owner
        if (miner.data.genius - rs.premiumGenius != 0) {
            if (benevolence == 0) {
                // Payout goes to the owner
            if (miner.data.share & MINER_SHARE_RELEASED == 0) {
                    _unlock(owner, miner.data.genius - rs.premiumGenius);
                }
                else {
                    _admit(owner, miner.data.genius - rs.premiumGenius);
                }
            }

            // EEM mode is Benevolence
            else {
                if (miner.data.share & MINER_SHARE_RELEASED == 0) {
                    _lockExiled(miner.data.genius - rs.premiumGenius);
                }
                // Do nothing if the shares have already been released because
                // all Genius is already in the Exiled Supply.
            }
        } // End payout Net Genius

        // STEP 2: payout the Net Rewards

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
    function neCreditPayout(
        address owner,
        uint16 benevolence,
        uint80 rewards,
        LibGenius.MinerEndResults calldata miner
    ) external {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }


        uint256 netGenius;
        uint256 premiumGenius;
        uint256 treasuryGenius;

        unchecked {
            uint256 netGeniusCredit = _v2vault.clearGeniusCredit(
                PackedClearGeniusCredit({
                    owner: owner,
                    minerKey: miner.key,
                    benevolence: benevolence == 0 ? 0 : 1,
                    genius: miner.data.genius,
                    beneficiary: miner.beneficiary,
                normalSupply: benevolence == 0 ? 0 : uint88(supply().normal),
                    unused: 0,
                    startDay: miner.data.startDay
                })
            );

            // All Genius Credit is returned to the Vault, and what is remaining
            // is the raw GENI tokens permitted to enter the Normal Supply.
            netGenius = miner.data.genius - netGeniusCredit;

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

        // With the Benevolence ending mode, the only supply that will get into
        // the Normal Supply is the Treasury's revenue.
        if (benevolence == 0) {
            if (netGenius == 0) {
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

        if (treasuryGenius == 0) {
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
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }



        // STEP 1: return the Genius Credit to the Vault and calculate the
        // Net Genius to give to the owner.

        // The amount of Genius Credit "returned" to the Vault.  Any amount of
        // the Genius Credit that was not returned to the Vault is permitted to
        // enter circulation as Genius token! :)

        uint256 netGenius;
        // These are the Premiums for holding Genius Credit -- they are
        // different Premiums from those calculated for the Miner's Reward
        // Summary.
        uint256 premiumGeniusCredit;
        uint256 treasuryGeniusCredit;

        unchecked {
// Also, it may be less calculations to simply calculate the GROSS Genius Credit
            // Remember: Genius Credit may never enter the Normal Supply.  This
            // credit will be burned.
            uint256 netGeniusCredit = _v2vault.clearGeniusCredit(
                PackedClearGeniusCredit({
                    owner: owner,
                    minerKey: miner.key,

                    benevolence: benevolence == 0 ? 0 : 1,
                    genius: miner.data.genius,
                    beneficiary: miner.beneficiary,
                    normalSupply: benevolence == 0 ? 0 : uint88(supply().normal),
                    unused: 0,
                    startDay: miner.data.startDay
                })
            );

            netGenius = miner.data.genius - _min(
                miner.data.genius,
                netGeniusCredit + miner.rsPremium
            );

            // For LEM, it's much more probable that the `netGenius` can be 0.
            // It is worth the logical check.
            if (netGenius != 0) {
                // `premium` will be stored in PHI_PRECISION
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

        // STEP 1: handle the Net Genius
        if (benevolence == 0) {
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

    /**
     * @dev The Price of GENI relative to the `token`.  For example, to find the
     * price of "how much ETH (full atomic units) per GENI", or
     * "1 GENI = X ETH per GENI", then the function price(0x0) will return the
     * amount of full ETH units per GENI.  If the GENI token contract is passed
     * as the `token`, then the value will be 1.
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


    function virtualSupply() public view override returns(uint256) {
        return _v2vault.totalCredit().issued;
    }

    /**
     * @dev Let's the world know if Genius is in Phase 3
     */
    function phase3() external view returns(bool) {
        SupplyAccounting memory s = supply();
        return s.normal < _v2vault.outstandingCredit();
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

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
            _v2nftController.mintNft(PackedMintNft({
                recipient: participant,
                chances: uint96(PHI_PRECISION),
                mode: 0,
                weight: 0,
                salt: 1
            }));
        }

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
        uint256 flags,
        address callbackContract,
        bool mintNft
    ) external nonReentrant {
        _proofOfBenevolence(tokenAmount, mintNft);//settleCollateral, mintNft);
        if (callbackContract == address(0)) {
            return;
        }

        if (IPobReceiver(callbackContract).pob(tokenAmount, flags) == false) {
            revert EInvalidBenevolenceContract();
        }
    }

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
            MerkleProof.verify(proof, MERKLE_ROOT, node);
    }

    /**
     * @dev Adds the entirety of GENI from the account to be extra revenue for
     * Advanced Miners.
     */
    function addRevenue(uint256 amount) external nonReentrant {
        // Exile the tokens so miners can extract them
        _exile(msg.sender, amount);
        _v2calendar.increaseRevenue(amount);
    }

    function _updateSupplyBySummary(
        address beneficiary,
        uint256 period,
        CalendarResults memory results
    ) internal {

        if (period != 1) {
            revert DevInvalidPeriod(period);
        }

        _exile(NULL_ACCOUNT, results.minted);
        _admit(beneficiary, results.numPeriods * SUMMARY_REWARD_1_DAY);

    }

    function _admitBySummary(
        address beneficiary,
        uint256 period,
        uint256 numPeriods
    ) internal {
        uint256 miningRewards;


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

    /**
     * @dev  Internal function for the proof of benevolence, burns supply
     * specified by sender.
     * @param  tokenAmount  the amount of tokens from the user's wallet that
     * will be used benevolently.
     * @param  mintNft  If true, the end user has a chance of minting an NFT.
     */
    function _proofOfBenevolence(
        uint256 tokenAmount,
        bool mintNft
    ) internal {
        if (mintNft) {
            _v2nftController.mintNft(PackedMintNft({
                recipient: msg.sender,
                chances: uint96(PHI_DIV_100),
                mode: MODE_PRECALC,
                weight: uint88(tokenAmount),
                salt: 123000
            }));
        }

        unchecked {
        // distribute the tokens benevolently
        uint256 toAdv = tokenAmount * PHI_PRECISION / PHI;
        uint256 burnedIndefinitely = tokenAmount * PHI_NPOW_3 / PHI_PRECISION;
        uint256 toOa = tokenAmount - toAdv - burnedIndefinitely;

        // NOTE: if the settle collateral is the GENI token itself, then POB
        // will not settle Stability Pool debt.  Instead, it will redistribute
        // and burn the EOA's tokens according to the same tokenomics of
        // redistributing mining penalties.
        //
        // OR: if the settle collateral is not a collateral in the stability
        // pool that can be settled, then also do not attempt to settle.
            // STEP 1: Increase Daily Penalties so that Advanced Miners will
            // receive the burned tokens.
            _v2calendar.increaseRevenue(toAdv);

        _exile(msg.sender, toAdv + burnedIndefinitely);
        _update(msg.sender, treasury, toOa);

        emit ProofOfBenevolence(msg.sender, uint88(tokenAmount));
        } // end unchecked
    }
}

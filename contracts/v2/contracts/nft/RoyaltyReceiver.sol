// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// This Royalty Receiver Contract is NOT LICENSED FOR COPYING.
// (C) 2023. All Rights Reserved.
pragma solidity 0.8.26;
import "../Core.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-IERC20Permit.sol";

/*******************************************************************************
 *
 * GENFT Royalty Receiver Contract
 *
 * This contract receives all payments (including royalty payments) related to
 * all Genius Edition NFTs.  It is a benevolent actor for the Genius AI economy.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE ERRORS SPECIFIC TO THIS CONTRACT
 *
 ******************************************************************************/

error ErrorTransfer();
error ErrorZeroBalance();
error ErrorApproval();
error ErrorIssuedGenitosInvalid();
error ErrorNotEnoughWeight();
error ErrorNoMinersToEnd();
error ErrorNoSubscription();
error ErrorExpiredSubscription();
error ErrorBurnAmountInvalid();
error ErrorInvalidNFTAndAmounts();

/*******************************************************************************
 *
 * PRIVATE INTERFACES SPECIFIC TO THIS CONTRACT
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE CONSTANTS SPECIFIC TO THIS CONTRACT
 *
 ******************************************************************************/

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

struct Settings {
    uint128 subWeeklyBurnCost;
    uint128 subMonthlyBurnCost;
}


contract RoyaltyReceiver is GeniusCore {
    using SafeERC20 for IERC20;
    constructor() payable {
        _v2vault = IVaultPublic(GENIUS_CONTRACT_VAULT);
        _v2rewards = IRewardsPublic(GENIUS_CONTRACT_REWARDS);
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     * TODO: remove this comment line after reading: append name with v1/v2
     *
     *
     **************************************************************************/

    IVaultPublic internal immutable _v2vault;
    IRewardsPublic internal immutable _v2rewards;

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

    // Event to emit when the settings are successfully changed
    event SettingsChanged(uint128 newWeeklyBurnCost, uint128 newMonthlyBurnCost);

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
     * PUBLIC ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    // Variables
    uint256 public nextMinerToEnd;
    uint256 public totalMiners; // that are owned by RoyaltyReceiver

    // Initialize directly in the declaration
    Settings public subscriptionSettings = Settings({
        subWeeklyBurnCost: 2,
        subMonthlyBurnCost: 7
    });

    /**
     * RRC Subscriber: these users can claim the revenue opportunities.
     * address  the subscriber's account (msg.sender)
     * uint40  when their subscription expires
     */
    // Once the upgrade is applied, this flag will prevent the contract from
    // being upgraded again.
    bool public contractLocked;

    mapping(address => uint256) public subscription;
    // The (default) cost to subscribe to this contract's revenue features.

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
.
    /// @notice Update both the weekly and monthly burn costs in GENFT tokens.
    /// @param _weeklyAmount The amount of GENFT tokens to set as the weekly burn cost.
    /// @param _monthlyAmount The amount of GENFT tokens to set as the monthly burn cost.
    /// @dev Reverts if the caller is not the grantor, if any of the amounts are invalid,
    ///      or if the weekly amount is not less than the monthly amount.
    function setBurnCosts(uint128 _weeklyAmount, uint128 _monthlyAmount) external onlyGrantor {
        if (_weeklyAmount == 0 || _monthlyAmount == 0 || _weeklyAmount >= _monthlyAmount) {
            revert ErrorBurnAmountInvalid();
        }

        subscriptionSettings.subWeeklyBurnCost = _weeklyAmount;
        subscriptionSettings.subMonthlyBurnCost = _monthlyAmount;

        emit SettingsChanged(_weeklyAmount, _monthlyAmount);
    }

    /***************************************************************************
     *
     *
     * MODIFIERS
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

    /**
     * @dev Fallback function must be declared as external
     */
    fallback() external payable {}

    /**
     *  @dev  Receive is a variant of fallback that is triggered when msg.data
     *        is empty.
     */
    receive() external payable {}

    /**
     * @dev Subscribes msg.sender through burning genfts. Subscription time
     * starts at the latter of the current timestamp or current subscription
     * time Amount added is constrained to four possibilities:
     *      - 1, 2, or 3 weeks or 1 month (30 day). NFT amounts that do not are
     *          less than the monthly cost but not aligned with weekly cost are
     *          reverted. Amounts above the monthly cost are accepted, not
     *          matter how high/over.
     * @param  genftIds  the GENFTs to burn
     * @param  amounts  the quantity of the GENFT IDs to burn.
     */
    function subscribe(
        uint256[] calldata genftIds,
        uint256[] calldata amounts
    ) external {
        uint256 tokensToBurn;
        uint256 numGenftIds = genftIds.length;
        uint256 numAmounts = amounts.length;

        if (numGenftIds != numAmounts || numGenftIds == 0 ){
            revert ErrorInvalidNFTAndAmounts();
        }

        while (numAmounts > 0){
            unchecked{
                --numAmounts;
                // Overflow is possible. Currently no clear downside (to contract) for overflow.
                tokensToBurn += amounts[numAmounts];
            }
        }

        // STEP 1: ensure the proper amount of GENFTs is selected
        // We need to revert if the amount of tokens to burn is 0, 1, 3, 5.
        //
        // 2 = 1-week sub
        // 4 = 2-week sub
        // 6 = 3-week sub
        // 7 = 1-month sub
        //
        // Therefore, revert as an invalid amount if:
        //      burn < (monthly cost) && burn % (weekly cost) != 2
        //      burn == 0
        //
        // 'burn' can be greater than 7 because the user is allowed to burn more
        // GENFTs for the sake of burning.

        if (
            (tokensToBurn < subscriptionSettings.subMonthlyBurnCost
                && tokensToBurn % subscriptionSettings.subWeeklyBurnCost != 0)
            || tokensToBurn == 0
        ) {
            // NOTE: if genftIds array length does not match amounts, then the
            // ERC1155 burn functionality will revert due to a requirement not
            // being met.
            revert ErrorBurnAmountInvalid();
        }

        // STEP 2: create a base subscriptionTime if previous subscription expired or never created
        // cache subscription[msg.sender] for gas saving purposes
        uint256 subscriptionTime = subscription[msg.sender];
        if (subscriptionTime < block.timestamp) {
            subscriptionTime = block.timestamp;
        }

        // STEP 3: add the subscription time for the subscriber.  Here, we will
        // do the subscription for monthly or weekly for X weeks.
        // Therefore, do monthly if:
        //      burn >= (monthly cost)
        unchecked {
            if (tokensToBurn >= subscriptionSettings.subMonthlyBurnCost) {
                // Subscribe the user for 1 month
                subscriptionTime += 30 days;
            }
            else {
                // Subscribe the user for either 1, 2, etc. weeks
                subscriptionTime += uint40(
                    7 days
                    * tokensToBurn
                    / subscriptionSettings.subWeeklyBurnCost
                );
                // ^-- + 7 days * burn / (weekly cost)
            }
        } // end unchecked

        // store to state
        subscription[msg.sender] = subscriptionTime;

        // Finally: accept the payment :)
        _v2nftController.burnGenftBatch(msg.sender, genftIds, amounts);
    }

    /**
     * @dev  End a collateral miner, current miner index increased.  The msg
     *       sender receives a reward of the collateral (or all) of their choice
     *       from the Royalty Receiver pool.  Why not choose all collaterals?
     *       Because it may not be worth the gas!
     * @param  targetTokens  The Collateral tokens that will reward the caller.
     * @param  genftIds  the GENFT IDs that will be burned for payment
     * @param  amounts  the amount to be burned per GENFT
     */
    function endMiner(
        address[] calldata targetTokens,
        uint256[] calldata genftIds,
        uint256[] calldata amounts
    ) external nonReentrant {
        uint256 nextMinerToEndCached = nextMinerToEnd;
        if (nextMinerToEndCached == totalMiners) {
            revert ErrorNoMinersToEnd();
        }
        uint256 totalTargetedTokens = targetTokens.length;

        // STEP 1: only allow subscribers to end miners
        {
            LibGenius.MinerStorage memory miner
                = _v2miners.minerStorage(address(this), nextMinerToEndCached);

            uint256 cgd = currentGeniusDay();
            bool subscribed;

            // if the next miner to end is within the 7-day grace period, require
            // that the msg.sender is subscribed in order to call this function.

            if (cgd < miner.startDay + miner.promiseDays + 7) {
                // always true (reverts otherwise)
                subscribed = _checkUserSubscription();
            }
            else {
                // if we are outside of the 7-day grace period, then anyone is
                // allowed to call this--whether they are a subscriber or not.
                subscribed = block.timestamp < subscription[msg.sender];
            }

            // STEP 1A: end the miner

            _v2rewards.endMining(nextMinerToEndCached, true, false);
            unchecked { ++nextMinerToEnd; }

            // STEP 1B: handle the GENFT "burn payment" -- depending on how many
            // token rewards were claimed.  The msg.sender will not receive a reward
            // if they did not specify any tokens OR if they have not subscribed!
            if (totalTargetedTokens == 0 || !subscribed) {
                return;
            }
        }

        // STEP 2: Revert if tokens offered for burning below required amount
        // Gather the number of tokens to burn -- must be >= number of tokens
        // to gather the reward for.  NOTE: it is possible and allowed to burn
        // more tokens than necessary.
        {
            uint256 tokensToBurn;
            uint256 amountLength = amounts.length;
            uint256 i;
            do {
                // NOTE: overflow can happen here, but since it only hurts the
                // user if it overflows, we keep it.
                unchecked {
                    tokensToBurn += amounts[i];
                    ++i;
                }
            } while (i < amountLength);

            // NOTE: the amount of tokens to be burned is allowed to be more
            // than 1 GENFT per 'token commission reward' paid to the user.
            // This allows end users to burn more tokens for the sake of burning
            // and making a GENFT more rare :)
            if (tokensToBurn < totalTargetedTokens) {
                revert ErrorBurnAmountInvalid();
            }
        }

        // STEP 3: accept the payment :)
        _v2nftController.burnGenftBatch(msg.sender, genftIds, amounts);

        // STEP 4: pay out rewards to msg.sender
        // caller will receive ~14.5% of the balance of all tokens specified.
        //
        // NOTE: RoyaltyReceiver must have a balance of at least 7 of the smallest
        // units in order for msg.sender to receive any reward.

        for (uint256 i = 0; i < totalTargetedTokens;) {
            uint256 balance = targetTokens[i] == address(0)
                ? address(this).balance
                : IERC20(targetTokens[i]).balanceOf(address(this));
            if (balance < 7) {
                unchecked { ++i; }
                continue;
            }

            uint256 reward;
            unchecked {
                reward = balance * PHI_NPOW_4 / PHI_PRECISION;
            }

            // Handle native token
            if (targetTokens[i] == address(0)) {
                _payEoaNativeToken(reward);
            }
            else {
                IERC20(targetTokens[i]).transfer(msg.sender, reward);
            }

            unchecked { ++i; }
        }
    }

    /**
     * @dev Creates a Credit Miner token if not GENI, otherwise performs a Proof
     * of Benevolence.  msg.sender is given a 10% of PHI reward for this action.
     * @param  token  will be used mint the new miner
     * @param  genft  the GENFT ID that will be burned
     * @param  force  the token will be 'deployed' for benefitting Genius users
     *                even if the resulting miner is smaller than average.
     */
    function deployToken(
        address token,
        uint256 genft,
        bool force
    ) external nonReentrant {
        _checkUserSubscription();

        // First: burn the GENFT token
        _v2nftController.burnGenft(msg.sender, genft);

        uint256 balance = token == address(0)
            ? address(this).balance
            : IERC20(token).balanceOf(address(this));
        if (balance == 0) {
            revert ErrorZeroBalance();
        }

        // Step 1: Calculate the reward

        // 1,000 trillion units for a 18 precision token, 27 precision PHI_10.
        // This will not overflow.
        uint256 reward;
        // If the token is not GENI, then we need to figure out the amount of
        // Genius Credit.
        uint256 geniCreditAmount;

        unchecked {
            reward = balance * PHI_DIV_10 / PHI_PRECISION;

            geniCreditAmount = token != GENIUS_CONTRACT_TOKEN
                ? _calcGeniusDebtToIssue(token, balance - reward)
                : balance;
        }

        // Step 2: If not forced, revert if weight not sufficient
        uint256 weight = _v2vault.geniusWeight(geniCreditAmount);

        // the weight of the miner we are about to create is larger
        // than the average miner, and therefore the msg.sender will receive a reward.
        if (weight > PREMIUM_PRECISION && reward > 0) {
            // send msg.sender their reward
            if (token == address(0)) {
                _payEoaNativeToken(reward);
            }
            else {
                IERC20(token).transfer(msg.sender, reward);
            }

            unchecked { balance -= reward; }
        }
        else if (!force && reward > 0) {
            // Revert if there's not enough weight.
            revert ErrorNotEnoughWeight();
        }

        // Step 3: Create a Miner

        // Scenario 1: Issue Genius Credit.

        // This will revert if the Collateral Vault is no-longer accepting the
        // token to issue credit or if there are any other issues.
        if (token != GENIUS_CONTRACT_TOKEN) {
            if (token == address(0)) {
                _v2vault.issueGeniusCredit{ value: balance }(
                    LibGenius.PackedNewGeniusMiner({
                        token: 0x0000000000000000000000000000000000000000,
                        amount: uint96(balance),
                        beneficiary: address(0),
                        flags: uint16(MINER_SHARE_PACK16_CREDIT
                            | MINER_SHARE_PACK16_POLICY),
                        promiseDays: 90,
                        unused1: 0,
                        coAccess: address(0)
                    })
                );
            }
            else {
                if (
                    !IERC20(token).approve(GENIUS_CONTRACT_VAULT, balance)
                ) {
                    revert ErrorApproval();
                }

                _v2vault.issueGeniusCredit(LibGenius.PackedNewGeniusMiner({
                    token: token,
                    amount: uint96(balance),
                    beneficiary: address(0),
                    flags: uint16(MINER_SHARE_PACK16_CREDIT
                        | MINER_SHARE_PACK16_POLICY),
                    promiseDays: 90,
                    unused1: 0,
                    coAccess: address(0)
                }));
            }

            unchecked { ++totalMiners; }
            return;
        }

        // Scenario 2: Proof of Benevolence GENI tokens.
        _v2genius.proofOfBenevolence(balance, 0, address(0), false);
    }

    /**
     * @dev Unlocks the Collateral Vault Refund for this RRC contract's
     *      account.
     */
    function unlockVaultRefund() external {
        // If GENI is in Phase 3, then it's better to "expire" the RRC's own
        // refund.  Everyone profits.  Only do this if the contract is locked,
        // meaning that the ability to expire one's own refund BEFORE THE
        // EXPIRATION TIME will be available.

        if (_v2genius.phase3()) {
            _v2vault.expireOwnRefund();
        }
        else {
            // If there is any issue, function will revert ErrorNativeTokenTransfer
            _v2vault.claimRefund();
        }
    }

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
     * @dev Pay the EOA an amount of native tokens as a reward.  Before calling
     * this function, check that the 'reward' is greater than zero.  All calls
     * to this function, at the moment of this commit, have code that ensures
     * the 'reward' parameter is > 0.
     * @param  reward  the amount to pay in the native token's smallest units.
     */
    function _payEoaNativeToken(uint256 reward) internal {
        (bool success, ) = payable(msg.sender).call{value: reward}("");
        if (!success) {
            revert ErrorTransfer();
        }
    }

    /**
     * @dev checks the user's subscription; either reverts or returns True.
     * @return bool always True; will revert if false
     */
    function _checkUserSubscription() internal view returns(bool) {
        uint256 _sub = subscription[msg.sender];
        if (block.timestamp > _sub) {
            if (_sub == 0) {
                revert ErrorNoSubscription();
            }

            // The subscription has expired
            revert ErrorExpiredSubscription();
        }

        return true;
    }

    /**
     * @dev    calculate Genius debt to be issued - internal function
     * @param  token  will be used mint the new miner
     * @param  amount  token amount
     */
    function _calcGeniusDebtToIssue(address token, uint256 amount)
        internal
        view
        returns (uint256)
    {
        uint256 rSupply = _v2genius.entireSupply();

        // Call the new function to fetch all metrics in one go
        (uint256 localMaxSystemDebt, uint256 rate, uint256 totalIssuedGenitos, uint256 maxTxDebt) =
            _v2vault.getStabilityMetricsForRoyaltyReceiver(rSupply, token);

        uint256 geniusDebtAmount = amount * GENIUS_PRECISION / rate;

        unchecked {
            // assign geniusDebtAmount or ceiling value (maxTxDebt)
            uint256 newIssuedGenitos = geniusDebtAmount > maxTxDebt
                ? maxTxDebt : geniusDebtAmount;

            if (totalIssuedGenitos + newIssuedGenitos > localMaxSystemDebt) {
                newIssuedGenitos = localMaxSystemDebt - totalIssuedGenitos;
            }

            if (newIssuedGenitos > MINER_MAX_GENIUS) {
                newIssuedGenitos -= MINER_MAX_GENIUS;
            }

            if (totalIssuedGenitos + newIssuedGenitos > MAX_ISSUED_GENITOS) {
                newIssuedGenitos = MAX_ISSUED_GENITOS - totalIssuedGenitos;
            }
            if (newIssuedGenitos == 0) revert ErrorIssuedGenitosInvalid();

            return newIssuedGenitos;
        } // end unchecked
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

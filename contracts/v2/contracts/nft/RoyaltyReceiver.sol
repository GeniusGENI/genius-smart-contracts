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

// TODO: is the proper thing to do REALLY 'payable' here?  Or "contract Name is payable" ?
    // Payable constructor allows the contract to receive Ether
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
// TODO: gas optimization
// Combine these!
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
// TODO: Allow the Special Access NFTs to have a free 1 month subscription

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

    // TODO -- from how the math works in subscription(), it would make sense for monthly
    // amount to be at least 3x the weekly. However, it will function when this is not so.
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

// TODO: gas optimization
// We do not need 'edition' any more because burning a GENFT assumes the latest
// edition, always!  The NFT Controller now handles all of this.  Like it should
// have in the beginning :D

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

// TODO -- check if this is necessary, as another comment says it is checked in burn functionality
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

// TODO: discuss
// I do not believe this is necessary.  UI can check token addresses without
// this functionality implemented into the contract.

//    /**
//     * @dev  get the balance of the contract for a given token (native, erc20)
//     * @param  tokenAddress  the address of the token to retrieve balance for
//     */
//    function balanceOf(address tokenAddress) external view returns (uint256) {
//        return tokenAddress == address(0) ?
//            address(this).balance :
//            IERC20(tokenAddress).balanceOf(address(this));
//    }

// TODO: discuss
/// It seems like there should be only one way to end the miner and support functions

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
// TODO: security
// I understand that this needs to be nonReentrant when the native token is
// used; however, does it need to be nonReentrant for an ERC20?  Are there even
// ERC20 contracts that have a reentrancy attack on them?  Of course, the only
// ERC20s that will be approved definitely won't have something like this... or
// at least they should not be able to execute a function from the EOA (who is
// potentially a malicious contract...)
        uint256 nextMinerToEndCached = nextMinerToEnd;
        if (nextMinerToEndCached == totalMiners) {
            revert ErrorNoMinersToEnd();
        }
        uint256 totalTargetedTokens = targetTokens.length;

// TODO -- "Step 1" does not match the code
/// anyone can end the miner after 7 days. They just don't get a reward
        // STEP 1: only allow subscribers to end miners
        {
            // TODO -- this function does not seem to exist
            /// all we are finding out if this is within grace or not, so could potentially get this information elsewhere,
            /// like on .endMiner of external contract
            LibGenius.MinerStorage memory miner
                = _v2miners.minerStorage(address(this), nextMinerToEndCached);

            // TODO -- this could potentially be done locally -- if tempo is only for development
            /// and geniusDay only depends on one constant. Thus, we could avoid one CCC.
            uint256 cgd = currentGeniusDay();
            bool subscribed;

            // if the next miner to end is within the 7-day grace period, require
            // that the msg.sender is subscribed in order to call this function.
            // TODO -- consider making "7" into a constant, like MINING_GRACE_PERIOD, and declare it elsewhere, in LibGenius or top of this function
            // TODO -- as is, this can be called any time -- even before the miner has completely served its promiseDays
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
            // TODO -- there is currently no endMiner function in genius
            /// review if revert happens
            _v2rewards.endMining(nextMinerToEndCached, true, false);
            unchecked { ++nextMinerToEnd; }

            // STEP 1B: handle the GENFT "burn payment" -- depending on how many
            // token rewards were claimed.  The msg.sender will not receive a reward
            // if they did not specify any tokens OR if they have not subscribed!
// TODO -- review logic of subscribed, which is never false
// TODO -- contradictory directions with "Step 1". Do we end the miner or not if not subscribed?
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

// TODO: discuss
// Does this actually cost less gas than having i < amounts.length within the
// loop?  My guess is yes considering the constant conditional check; however,
// this is solidity we are talking about so I'm looking for a definite answer :)
// I believe solidity 0.8.23 already handles these items.  Well, while I see
// it here now, I'm going to change the `for` loop into a `do...while`.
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

// TODO: test case
// Consider checking for 0 amount and reverting.  Currently, the 0 check is not
// happening because the implementation assumes that the end user will not get
// anything out of the setting 0 tokens to be burned.

        // STEP 3: accept the payment :)
        // TODO -- there is no confirmation of ownership. This allows Alice to burn Bob's tokens.
        _v2nftController.burnGenftBatch(msg.sender, genftIds, amounts);

        // STEP 4: pay out rewards to msg.sender
        // caller will receive ~14.5% of the balance of all tokens specified.
        //
        // NOTE: RoyaltyReceiver must have a balance of at least 7 of the smallest
        // units in order for msg.sender to receive any reward.

// TODO: implement
// Use `do...while` instead of `for`.

        // TODO -- to pay out 14.6% of the balance seems enormously huge
        /// Shouldn't this number be constrained to the balance of a particular miner?
        /// Attack vector examples: I create 10 minimal miners, let them go beyond 7 days, then call
        /// this.endMiner() to drain most of the rewards from the entire contract
        for (uint256 i = 0; i < totalTargetedTokens;) {
// TODO: gas optimization
// Instead of reading the balance, ask the UI to supply the balance.  If they
// supply too much or too little...then they are SOL!
            uint256 balance = targetTokens[i] == address(0)
                ? address(this).balance
                : IERC20(targetTokens[i]).balanceOf(address(this));
// TODO -- consider making this 7 a constant state variable and put in LibGenius
/// However, this 7 is different than the other 7s in this contract
            if (balance < 7) {
                unchecked { ++i; }
// TODO: we actually want to break here, right?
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

// TODO: why was this commented out with rewards code?  Inspect this
// functionality...it may be broken now :(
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
// TODO: does this need to be nonReentrant?
        _checkUserSubscription();

        // First: burn the GENFT token
// TODO -- there is no confirmation of ownership. This allows Alice to burn Bob's tokens.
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

// TODO -- is there a reason the reward isn't counted in the geniCreditAmount for genius? ie, balance -reward
// <answer> Yes, the importance of this calculation is to determine the *weight*
// of the miner.  Once the weight is determined, then it is known whether or not
// the caller will receive the reward.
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
// TODO -- consider having "90" a constant in LibGenius
// TODO -- this function doesn't seem to exist
                _v2vault.issueGeniusCredit{ value: balance }(
                    LibGenius.PackedNewGeniusMiner({
// TODO: gas optimization
// OK question: if we simply set `token: address(0)` here, would some pips of
// gas be saved from not accessing memory?  Surely that is the case... ok I'm
// gunna just set it to the zero address.  GAS OPTIMIZATION QUESTION: does the
// solidity compiler automatically change address(0) to 0x0000.0000?  Or is
// actual processing done within the contract every single time?
                        token: 0x0000000000000000000000000000000000000000,
// TODO: we must ensure that 'balance' is not a number > uint96 !!
                        amount: uint96(balance),
// TODO: research ... who is the beneficiary?
                        beneficiary: address(0),
// TODO: when the 'advanced' policy changes (if it does), we'll need to swap
// the advanced flag ... or remove it.
                        flags: uint16(MINER_SHARE_PACK16_CREDIT
                            | MINER_SHARE_PACK16_POLICY),
                        promiseDays: 90,
                        unused1: 0,
                        coAccess: address(0),
                        unused2: 0
                    })
                );
            }
            else {
// TODO: gas optimization (CCC Policy)
// Why not just attempt to execute the {issueGeniusCredit} function, anyways?
// Won't the ERC20 fail (or return 0?) if a transfer does not happen?  This is
// extremely important because if anyone approves an ERC20 that they do not
// understand (an ERC20 that does not revert or return 0 if a transfer fails)
// then someone can continually issue credit to capacity, thus locking legit
// people out of issuing credit, and earn Genius revenue for free simply by
// running {issueGeniusDebt} or this function without themselves (or this
// contract) having a balance for the selected ERC20.
                if (
// TODO: we likely cannot 'fix' this because I am certain ERC20 does not have a
// combination of approve/transfer in 1 call.  HOWEVER, we could always increase
// the approved balance by 1 (unchecked!) so that users who deposit a balance
// are not affected by the cost to WRITE to a new slot (they will always be
// updating the balance slot).
                    !IERC20(token).approve(GENIUS_CONTRACT_VAULT, balance)
                ) {
                    revert ErrorApproval();
                }

                _v2vault.issueGeniusCredit(LibGenius.PackedNewGeniusMiner({
// TODO: once all TODOs for the prior {issueGeniusCredit} are complete, apply
// them here as well.
                    token: token,
                    amount: uint96(balance),
                    beneficiary: address(0),
                    flags: uint16(MINER_SHARE_PACK16_CREDIT
                        | MINER_SHARE_PACK16_POLICY),
                    promiseDays: 90,
                    unused1: 0,
                    coAccess: address(0),
                    unused2: 0
                }));
            }

            unchecked { ++totalMiners; }
            return;
        }

        // Scenario 2: Proof of Benevolence GENI tokens.
// TODO: when end mining, ONLY IF PHASE 3, POB the collateral for the miner.
// While doing that, we'll want POB to be aware (when calling the GENIUS contract, or
// maybe Mines contract?) to call Phase3 only once while doing whatever needs to be
// done to prevent multiple CCCs xD

// TODO -- review. This was condensed because of a request to remove try/catch.
// POB will be updated to accept parameters in the future...
        _v2genius.proofOfBenevolence(balance, address(0), false);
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

// TODO: CCC policy -- major gas optimization!
// 3 CCCs (Genius and Vault)
// 1 slot storage read (Genius)
// 1 slot storage read (Vault)
// And {expireOwnRefund} is assumed to be doing things gas-efficiently.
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

// TODO -- msg.sender should not be used if we expect these to be called by a another contract
/// consider adding an address parameter
// TODO -- review functions that use this for reentrancy-attacks vectors

    /**
     * @dev Pay the EOA an amount of native tokens as a reward.  Before calling
     * this function, check that the 'reward' is greater than zero.  All calls
     * to this function, at the moment of this commit, have code that ensures
     * the 'reward' parameter is > 0.
     * @param  reward  the amount to pay in the native token's smallest units.
     */
    function _payEoaNativeToken(uint256 reward) internal {
// TODO: security
// Can we just make this a nonReentrant function? :)  since native token
// payments are going out? :D
// It's probably good that we do that so that the external function itself does
// not unnecessarily use the mutex.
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

// TODO: implement
// Re-implement this function.  Maybe the Vault can have a function to calculate
// this?  Or maybe that just costs too much gas... well, this function will be
// calling the Vault contract anyways, so there is no concern with the CCC.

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
// TODO: rename `rSupply` to `entireSupply`, as that is the better name used now
        uint256 rSupply = _v2genius.entireSupply();
// TODO -- keeping these 4 calls to stabilityContract until they are fully implemented by getStabilityMetricsForRoyaltyReceiver
//        uint256 localMaxSystemDebt = stabilityContract.maxSystemDebt(rSupply);
//        uint256 rate = stabilityContract.issueRate(token);
//        uint256 totalIssuedGenitos = stabilityContract.totalIssuedGenitos();
//        uint256 maxTxDebt = stabilityContract.maxTxDebt(rSupply);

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

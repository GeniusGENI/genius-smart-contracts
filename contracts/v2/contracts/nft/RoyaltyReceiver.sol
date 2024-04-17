// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// This Royalty Receiver Contract is NOT LICENSED FOR COPYING.
// (C) 2023. All Rights Reserved.
pragma solidity 0.8.23;

import "./GeniusAccessor.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-IERC20Permit.sol";
import {LibGenius} from "../LibGenius.sol";

    struct Miner {
    // Slow 1: 256 bits
    bool policy;
    bool auctioned;
    bool exodus;
    uint16 startDay;
    uint16 promiseDays;
    uint16 lemClaimDay;
    uint88 rewardShares;
    uint96 penaltyDelta;

    // Slot 2: 208 bits
    uint8 transferFlags;
    uint40 ended;
    uint64 principal;
    uint96 debtIssueRate;
}

struct EcosystemContracts {
    address calendarAddress;
    address geniAddress;
    address genftControllerAddress;
    address stabilityAddress;
    address minersAddress;
    address penaltyAddress;
    address approvalAddress;
}

struct Settings {
    uint128 subWeeklyBurnCost;
    uint128 subMonthlyBurnCost;
}

interface IMiners {
    // The locked contract version for POB.  For the unlocked version, use the
    // dynamic calling method (function signature).
    function proofOfBenevolence(
        uint256 tokenAmount,
        address callbackContract,
        uint256 params,
        bool mintNft
    ) external;

    function minerStore(address owner, uint256 minerIndex)
        external view returns(Miner memory miner);
}

// TODO -- this is now the vault. Rename?
interface IStability {
    function issueGeniusDebt(
        address collateralToken,
        uint256 collateralAmount,
        uint256 promiseDays,
        bool mintNft
    ) external payable;

    function maxSystemDebt(uint256 supply) external view returns (uint256);

    function totalIssuedGenitos() external view returns (uint256);

    function issueRate(address token) external view returns (uint256);

    function maxTxDebt(uint256 supply) external view returns (uint256);

    function claimRefund() external;

    function expireOwnRefund() external;

    function getStabilityMetricsForRoyaltyReceiver(uint256 _rSupply, address _token)
    external
    view
    returns (
        uint256 localMaxSystemDebt,
        uint256 rate,
        uint256 totalIssuedGenitos,
        uint256 maxTxDebt
    );
}

interface IPenalty {
    function minerWeight(uint256 _principal) external view returns (uint256);
}

interface IGenftAbstract {
    function burn(address account, uint256 id, uint256 amount) external;

    function burnBatch(
        address account,
        uint256[] memory ids,
        uint256[] memory amounts
    ) external;
}


contract RoyaltyReceiver is ReentrancyGuard {
    using SafeERC20 for IERC20;

    // Errors
    error ErrorTransfer();
    error ErrorNotAllowed();
    error ErrorNullAddress();
    error ErrorZeroBalance();
    error ErrorApproval();
    error ErrorIssuedGenitosInvalid();
    error ErrorNotEnoughWeight();
    error ErrorInvalidGenius();
    error ErrorAlreadyUpgraded();
    error ErrorNoMinersToEnd();
    error ErrorInvalidEdition();
    error ErrorNoSubscription();
    error ErrorExpiredSubscription();
    error ErrorBurnAmountInvalid();
    error ErrorInvalidNFTAndAmounts();

    // Constants
    uint256 internal constant PHI = 1618033988749894848204586834;
    uint256 internal constant PHI_10_PERC = 161803398874989484820458683;
    uint256 internal constant PHI_NPOW_4 = 145898033750315455386239496;
    uint256 internal constant PHI_PRECISION = 1000000000000000000000000000;

    // Same as Penalty Counter Precision: 10 ** 12
    uint256 internal constant WEIGHT_PRECISION = 10**12;
    uint256 internal constant MAX_GENITO_PRINCIPAL = 4444000000000000000;
    // GENIUS PRECISION
    uint256 internal constant GENIUS_PRECISION = 10**9;
    uint256 internal constant MAX_ISSUED_GENITOS = 2**254 - 1;

    // Variables
    uint256 public nextMinerToEnd;
    uint256 public totalMiners;

    address public calendarAddress;
    address public currentEditionCache;
    address public genftControllerAddress;
    address public geniAddress;
    address public minersAddress;
    address public penaltyAddress;
    address public stabilityAddress;

    ICalendar public calendarContract;
    IGenftController public genftControllerContract;
    IGenius public geniContract;
    IMiners public minersContract;
    IStability public stabilityContract;

    /**
     * RRC Subscriber: these users can claim the revenue opportunities.
     * address  the subscriber's account (msg.sender)
     * uint40  when their subscription expires
     */
    mapping(address => uint256) public subscription;
    // The (default) cost to subscribe to this contract's revenue features.

    // Initialize directly in the declaration
    Settings public subscriptionSettings = Settings({
        subWeeklyBurnCost: 2,
        subMonthlyBurnCost: 7
    });

    // TODO -- these are not used anywhere -- why are they here? Are they constant? In use?
    // deadline for permit
    uint256 deadline =
        0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;
    uint256 maxFee =
        0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;

    // Once the upgrade is applied, this flag will prevent the contract from
    // being upgraded again.
    bool public contractLocked;

    /***************************************************************************
     *
     *
     * Events
     *
     *
     **************************************************************************/


    event ContractAddressesUpdated(EcosystemContracts contracts);

    // Event to emit when the settings are successfully changed
    event SettingsChanged(uint128 newWeeklyBurnCost, uint128 newMonthlyBurnCost);

    /***************************************************************************
     *
     *
     * Fallback Functions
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

    /***************************************************************************
     *
     *
     * Constructor
     *
     *
     **************************************************************************/

    // Payable constructor allows the contract to receive Ether
    constructor(
        address _calendarAddress,
        address _geniAddress,
        address _genftControllerAddress,
        address _minersAddress,
        address _penaltyAddress,
        address _stabilityAddress
    ) payable {
        // Since we cannot "Check for Genius" (the next function implemented)
        // at this point, checking for a zero address will suffice.  It is the
        // 'upgrade' function that will inevitably do a valid "Check for
        // Genius".
        if (
            _calendarAddress == address(0) ||
            _geniAddress == address(0) ||
            _stabilityAddress == address(0) ||
            _minersAddress == address(0) ||
            _penaltyAddress == address(0) ||
            _genftControllerAddress == address(0)
        ) {
            revert ErrorNullAddress();
        }

        // TODO -- consider if we want to save the addresses as addresses. They can always converted
        // TODO -- why do some of these have saved interface variables and others don't?
        // TODO -- review use of interface variable, as some are created dynamically
        /// from the interface via address(calendarContract)
        calendarAddress = _calendarAddress;
        genftControllerAddress = _genftControllerAddress;
        geniAddress = _geniAddress;
        minersAddress = _minersAddress;
        penaltyAddress = _penaltyAddress;
        stabilityAddress = _stabilityAddress;

        calendarContract = ICalendar(_calendarAddress);
        genftControllerContract = IGenftController(_genftControllerAddress);
        geniContract = IGenius(_geniAddress);
        minersContract = IMiners(_minersAddress);
        stabilityContract = IStability(_stabilityAddress);
    }



    /***************************************************************************
     *
     *
     * MODIFIERS
     *
     *
     **************************************************************************/

    /// @notice Modifier to restrict function access to the grantor of the geniContract only.
    /// @dev Uses the internal function requireIsGrantor to perform the check.
    modifier onlyGrantor() {
        requireIsGrantor();
        _;
    }

    /**
     * @dev  wrapper to only allow the current edition to be specified
     * @param  _edition  the ERC-1155 contract address
     */
    modifier editionIsCurrent(address _edition) {
        if (_edition != currentEditionCache) {
            // The latest edition could have been updated, so grab the latest
            // value from Genius!
            if (contractLocked) {
                currentEditionCache = genftControllerContract
                    .currentEditionAddress();
            }
            else {
                currentEditionCache = genftControllerContract
                    .currentEdition().editionAddress;
            }

            if (currentEditionCache != _edition) {
                revert ErrorInvalidEdition();
            }
            _;
        }
        else {
            // if the _edition parameter is address(0), we do not need to revert
            // because the null address will never issue GENFTs :D  ...right? ;)
            _;
        }
    }


    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    // TODO -- change name if add more settings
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

    /// @notice Locks the contract to prevent further upgrades.
    /// @dev Reverts if the caller is not the grantor. Sets `contractLocked` to true.
    function lockContract() external onlyGrantor {
        contractLocked = true;
    }

    /**
     *
     * @notice Upgrades the contract by setting new contract addresses.
     * @dev  Allows the Grantor one chance to change/update the contract
     *       addresses.  This will be only for a future upgrade. Reverts
     *       if the contract is already locked, the caller is not the grantor,
     *       any of the new addresses match the old ones, or if `_approvalAddress`
     *       is zero. Verifies each new contract has Genius-specific functionality.
     *       Approves a token transfer for the upgrade.
     * @param  _contracts Ecosystem contracts
     */
    function upgrade(EcosystemContracts memory _contracts) external onlyGrantor {
        // STEP 0: enforce that this function can only be called once.
        if (contractLocked) {
            revert ErrorAlreadyUpgraded();
        }

        // STEP 1: only the Genius Grantor (of the current Genius contract) can
        // call this. This is done by onlyGrantor modifier.

        // When upgrading, these contracts *must* have a new contract address
        //
        // Also, none of the new contract addresses can be equal to the prior
        // contract addresses.  Mixing old contracts with new contracts will
        // simply not function properly will the upgrade.
        else if (
            _contracts.calendarAddress == calendarAddress ||
            _contracts.geniAddress == geniAddress ||
            _contracts.genftControllerAddress == genftControllerAddress ||
            _contracts.stabilityAddress == stabilityAddress ||
            _contracts.minersAddress == minersAddress ||
            _contracts.penaltyAddress == penaltyAddress ||
            _contracts.approvalAddress == address(0)
        ) {
            revert ErrorInvalidGenius();
        }

        // STEP 2: verify all contracts.  They must have Genius-specific
        // functionality to pass verification.

        // TODO -- compare for gas
        _checkForGenius(_contracts);
//        _checkForGeniusV2(_contracts);

        // STEP 3: approve upgrade contract to spend 1 Quadrillion of the
        // current Genius token (prior to calling this function) for this
        // contract.
        IERC20(_contracts.geniAddress).approve(_contracts.approvalAddress, 10**24);

        // STEP 4: update contracts to their upgraded version
        // upgrade addresses
        calendarAddress = _contracts.calendarAddress;
        genftControllerAddress = _contracts.genftControllerAddress;
        geniAddress = _contracts.geniAddress;
        minersAddress = _contracts.minersAddress;
        penaltyAddress = _contracts.penaltyAddress;
        stabilityAddress = _contracts.stabilityAddress;

        calendarContract = ICalendar(_contracts.calendarAddress);
        genftControllerContract = IGenftController(_contracts.genftControllerAddress);
        geniContract = IGenius(_contracts.geniAddress);
        minersContract = IMiners(_contracts.minersAddress);
        stabilityContract = IStability(_contracts.stabilityAddress);

        // Emit the event after successfully updating all addresses
        emit ContractAddressesUpdated(_contracts);

        // TODO -- confirm "contractLocked = true;". Adding this at it makes sense from the docs.
        // Lock contract
        contractLocked = true;
    }

    /**
     * @dev subscription cost: 2 GENFTs per week, 6 per month, max 6.
     * @param  edition  The GENFTs can only be from 1 edition per End Miner tx.
     * @param  genftIds  the GENFTs to burn
     * @param  amounts  the quantity of the GENFT IDs to burn.
     */
    function subscribe(
        address edition,
        uint256[] calldata genftIds,
        uint256[] calldata amounts
    ) external editionIsCurrent(edition) {
        uint256 tokensToBurn;
        uint256 numGenftIds = genftIds.length;
        uint256 numAmounts = amounts.length;

        if (numGenftIds != numAmounts || numGenftIds == 0 ){
            revert ErrorInvalidNFTAndAmounts();
        }

        while (numAmounts > 0){
            unchecked{--numAmounts;}
            // this is not unchecked because we don't control amounts and it is not constrained
            // TODO review if these can be unchecked because of other constraints
            tokensToBurn += amounts[numAmounts];
        }

//        for (uint256 i = 0; i < amounts.length; ) {
//            unchecked {
//            tokensToBurn += amounts[i];
//            i++;
//            }
//        }

        // TODO -- review for clarity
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

        // TODO -- review math below after clarifications from above comments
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
        // TODO -- there seems to be some scenarios where the math of these two may not make sense
        /// in other words, the below statement will sometimes be higher then the above
        /// what are we trying to achieve? Do we want a maxIncrease of 30 days?
        else {
            // Subscribe the user for either 1, 2, etc. weeks
            subscriptionTime += uint40(
                7 days * tokensToBurn / subscriptionSettings.subWeeklyBurnCost);
            // ^-- + 7 days * burn / (weekly cost)
        }
        } // end unchecked

        // store to state
        subscription[msg.sender] = subscriptionTime;

        // Finally: accept the payment :)
        IGenftAbstract(edition).burnBatch(msg.sender, genftIds, amounts);
    }


    /**
     * @dev  get the balance of the contract for a given token (native, erc20)
     * @param  tokenAddress  the address of the token to retrieve balance for
     */
    function balanceOf(address tokenAddress) external view returns (uint256) {
        return tokenAddress == address(0) ?
            address(this).balance :
            IERC20(tokenAddress).balanceOf(address(this));
    }


    // TODO -- Question: why does each contract seem to have an endMiner function?
    /// It seems like there should be only one way to end the miner and support functions
    /**
     * @dev  End a collateral miner, current miner index increased.  The msg
     *       sender receives a reward of the collateral (or all) of their choice
     *       from the Royalty Receiver pool.  Why not choose all collaterals?
     *       Because it may not be worth the gas!
     * @param  targetTokens  The Collateral tokens that will reward the caller.
     * @param  edition  The GENFTs can only be from 1 edition per End Miner tx.
     * @param  genftIds  the GENFT IDs that will be burned for payment
     * @param  amounts  the amount to be burned per GENFT
     */
    function endMiner(
        address[] calldata targetTokens,
        address edition,
        uint256[] calldata genftIds,
        uint256[] calldata amounts
    ) external editionIsCurrent(edition) nonReentrant {
        if (nextMinerToEnd == totalMiners) {
            revert ErrorNoMinersToEnd();
        }
        uint256 totalTargetedTokens = targetTokens.length;

        // TODO -- "Step 1" does not match the code
        /// anyone can end the miner after 7 days. They just don't get a reward
        // STEP 1: only allow subscribers to end miners
        {
            Miner memory miner = minersContract.minerStore(address(this),
                nextMinerToEnd);

            uint256 currentGeniusDay = calendarContract.getCurrentGeniusDay();
            bool subscribed;

            // if the next miner to end is within the 7-day grace period, require
            // that the msg.sender is subscribed in order to call this function.
            // TODO -- consider making "7" into a constant, like MINING_GRACE_PERIOD, and declare it elsewhere, in LibGenius or top of this function
            // TODO -- as is, this can be called any time -- even before the miner has completely served its promiseDays
            if (currentGeniusDay < miner.startDay + miner.promiseDays + 7) {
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
            geniContract.endMiner(nextMinerToEnd, true, false);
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
            uint256 amountLength = amounts.length;
            for (uint256 i = 0; i < amountLength; ) {
                // Note -- overflow can happen here, but
                // since it only hurts the user if it overflows, we keep it
                unchecked {
                    tokensToBurn += amounts[i];
                    ++i;
                }
            }

            // NOTE: the amount of tokens to be burned is allowed to be more
            // than 1 GENFT per 'token commission reward' paid to the user.
            // This allows end users to burn more tokens for the sake of burning
            // and making a GENFT more rare :)
            if (tokensToBurn < totalTargetedTokens) {
                revert ErrorBurnAmountInvalid();
            }
        }

        // STEP 3: accept the payment :)
        // TODO -- there is no confirmation of ownership. This allows Alice to burn Bob's tokens.
        IGenftAbstract(edition).burnBatch(msg.sender, genftIds, amounts);

        // STEP 4: pay out rewards to msg.sender
        // caller will receive ~14.5% of the balance of all tokens specified.
        //
        // NOTE: the tokens must have a balance of at least 7 of the smallest
        // units in order for the EOA to receive any reward.

        // TODO -- to pay out 14.6% of the balance seems enormously huge
        /// Shouldn't this number be constrained to the balance of a particular miner?
        /// Attack vector examples: I create 10 minimal miners, let them go beyond 7 days, then call
        /// this.endMiner() to drain most of the rewards from the entire contract
        for (uint256 i = 0; i < totalTargetedTokens;) {
            uint256 balance = targetTokens[i] == address(0)
                ? address(this).balance
                : IERC20(targetTokens[i]).balanceOf(address(this));
            // TODO -- consider making this 7 a constant state variable and put in LibGenius
            /// However, this 7 is different than the other 7s in this contract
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

    // TODO -- add more details to @dev please
    /**
     * @dev    deploy token
     * @param  token  will be used mint the new miner
     * @param  edition  the current edition for the GENFT to burn
     * @param  genft  the GENFT ID that will be burned
     * @param  force  the token will be 'deployed' for benefitting Genius users
     *                even if the resulting miner is smaller than average.
     */
    function deployToken(
        address token,
        address edition,
        uint256 genft,
        bool force
    ) external editionIsCurrent(edition) nonReentrant {
        _checkUserSubscription();

        // First: burn the GENFT token
        // TODO -- there is no confirmation of ownership. This allows Alice to burn Bob's tokens.
        // TODO -- removed unchecked after gas check, as I do not think it affects function calls
        unchecked {
            IGenftAbstract(edition).burn(msg.sender, genft, 1);
        }

        uint256 balance = token == address(0)
            ? address(this).balance
            : IERC20(token).balanceOf(address(this));
        if (balance == 0) {
            revert ErrorZeroBalance();
        }

        // 1,000 trillion units for a 18 precision token, 27 precision PHI_10.
        // This will not overflow.
        uint256 reward;
        // If the token is not GENI, then we need to figure out the amount of
        // Genius Credit.
        uint256 geniCreditAmount;

        unchecked {
            reward = balance * PHI_10_PERC / PHI_PRECISION;

            // TODO -- is there a reason the reward isn't counted in the geniCreditAmount for genius?
            geniCreditAmount = token != geniAddress
                ? _calcGeniusDebtToIssue(token, balance - reward)
                : balance;
        }

        uint256 weight = IPenalty(penaltyAddress).minerWeight(geniCreditAmount);

        // Scenario 0: the weight of the miner we are about to create is larger
        // than the average miner, and therefore the EOA will receive a reward.
        if (weight > WEIGHT_PRECISION && reward > 0) {
            // send the EOA their reward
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

        // TODO -- naming this Scenario 1 does not seem right as having scenario 1 does not exclude scenario 2.
        // However, because it has a return at the end, it seems like a scenario
        // Scenario 1: Issue Genius Credit.
        // This will revert if the Collateral Vault is no-longer accepting the
        // token to issue credit or if there are any other issues.
        if (token != geniAddress) {
            // If this is NOT the native token and we cannot approve the ERC20
//            if (
//                token != address(0) &&
//                !IERC20(token).approve(address(stabilityContract), balance)
//            ) {
//                revert ErrorApproval();
//            }

            if (token == address(0)) {
                // TODO -- consider have "90" a constant in LibGenius
                stabilityContract.issueGeniusDebt{ value: balance }(
                    token, balance, 90, false
                );
            }
            else {
                if (
                    !IERC20(token).approve(address(stabilityContract), balance)
                ) {
                    revert ErrorApproval();
                }

                stabilityContract.issueGeniusDebt(token, balance, 90, false);
            }

            unchecked { ++totalMiners; }
            return;
        }

        // Scenario 2: Proof of Benevolence GENI tokens.
        IERC20(token).approve(address(minersContract), balance);
        if (contractLocked) {
            // Post-Lock: token amount, call-back contract (will be NULL),
            // parameters (none), and False so no GENFT is minted.
            minersContract.proofOfBenevolence(
                balance,
                address(0),
                0,
                false
            );
        }
        else {
            // Legacy way to call Proof of Benevolence
            (bool success,) = minersAddress.call(
                abi.encodeWithSignature(
                    "proofOfBenevolence(uint256,address,address,bool)",
                    balance, geniAddress, address(0), false
                )
            );

            if (!success) {
                try minersContract.proofOfBenevolence(
                        balance,
                        address(0),
                        0,
                        false
                    )
                {}
                catch {
                    // Ouch!  An invalid Genius contract was attached.  Do not
                    // lock this Royalty Receiver Contract!
                    revert ErrorInvalidGenius();
                }
            }
        }   // end if contract locked (Proof of Benevolence)
    }

    /**
     * @dev Unlocks the Collateral Vault Refund for this RRC contract's
     *      account.
     */
    function unlockCvRefund() external {
        // If GENI is in Phase 3, then it's better to "expire" the RRC's own
        // refund.  Everyone profits.  Only do this if the contract is locked,
        // meaning that the ability to expire one's own refund BEFORE THE
        // EXPIRATION TIME will be available.

        if (contractLocked && geniContract.phase3()) {
            stabilityContract.expireOwnRefund();
            return;
        }

        // If there is any issue, function will revert ErrorNativeTokenTransfer
        stabilityContract.claimRefund();
    }


    /***************************************************************************
     *
     *
     * PRIVATE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev checks the user's subscription; either reverts or returns True.
     * @return  bool  always true -- will revert if false
     */
    function _checkUserSubscription() private view returns (bool) {
        uint256 mySubscription = subscription[msg.sender];
        if (block.timestamp > mySubscription) {
            if (mySubscription == 0) {
                revert ErrorNoSubscription();
            }
            // The subscription has expired
            revert ErrorExpiredSubscription();
        }

        return true;
    }

    /// @notice Checks each contract in a list to determine if they are Genius contracts by verifying a specific method output.
    /// @param _contracts ecosystem contracts.
    /// @dev Iterates over an array of addresses, trying to call the `PHI` function on each contract.
    /// Each call must not fail and must return a non-zero value, otherwise, reverts with `ErrorInvalidGenius`.
    /// This serves as EVIDENCE that each contract address in the list is a Genius contract.
    function _checkForGeniusV2(EcosystemContracts memory _contracts) private view {
        address[7] memory addresses = [
            _contracts.calendarAddress,
            _contracts.geniAddress,
            _contracts.genftControllerAddress,
            _contracts.stabilityAddress,
            _contracts.minersAddress,
            _contracts.penaltyAddress,
            _contracts.approvalAddress
        ];

        uint256 i = 0;
        unchecked {
            while (i < addresses.length) {
                try IGenius(addresses[i]).PHI() returns (uint256 phi) {
                    if (phi == 0) {
                        revert ErrorInvalidGenius();
                    }
                } catch {
                    revert ErrorInvalidGenius();
                }
                ++i;
            }
        }
    }

    /// @notice Checks each contract in a list to determine if they are Genius contracts by verifying a specific method output.
    /// @param _contracts ecosystem contracts.
    /// @dev Iterates over an array of addresses, trying to call the `PHI` function on each contract.
    /// Each call must not fail and must return a non-zero value, otherwise, reverts with `ErrorInvalidGenius`.
    /// This serves as EVIDENCE that each contract address in the list is a Genius contract.
    function _checkForGenius(EcosystemContracts memory _contracts) private view {
        if (!_isValidGeniusContract(_contracts.calendarAddress) ||
            !_isValidGeniusContract(_contracts.geniAddress) ||
            !_isValidGeniusContract(_contracts.genftControllerAddress) ||
            !_isValidGeniusContract(_contracts.stabilityAddress) ||
            !_isValidGeniusContract(_contracts.minersAddress) ||
            !_isValidGeniusContract(_contracts.penaltyAddress) ||
            !_isValidGeniusContract(_contracts.approvalAddress)) {
            revert ErrorInvalidGenius();
        }
    }

    /// @dev Checks if the provided address is a valid Genius contract by trying to access its PHI value.
    /// The function attempts to call the `PHI` function of the `IGenius` interface on the given address.
    /// @param _contractAddress The address of the contract to verify as a Genius contract.
    /// @return Returns `true` if the contract at `_contractAddress` implements the `PHI` function and it returns a non-zero value.
    /// If the `PHI` function call fails or returns zero, the function returns `false`.
    function _isValidGeniusContract(address _contractAddress) private view returns (bool) {
        try IGenius(_contractAddress).PHI() returns (uint256 phi) {
            // TODO -- this could check against the actual PHI value,
            /// however, if precision changes, this would be an issue
            return phi != 0;
        } catch {
            return false;
        }
    }

    // TODO -- msg.sender should not be used if we expect these to be called by a another contract
    /// consider adding an address parameter
    // TODO -- review functions that use this for reentrancy-attacks vectors
    /**
     * @dev    Pay the EOA an amount of native tokens as a reward.  Before
     *         calling this function, check that the 'reward' is greater than
     *         zero.  All calls to this function, at the moment of this commit,
     *         have code that ensures the 'reward' parameter is > 0.
     *
     * @param  reward  the amount to pay in the native token's smallest units.
     */
    function _payEoaNativeToken(uint256 reward) private {
        (bool success, ) = payable(msg.sender).call{value: reward}("");
        if (!success) {
            revert ErrorTransfer();
        }
    }


    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONS
     *
     *
     **************************************************************************/


/// @dev Ensures that the caller of the function is the grantor of the geniContract.
/// Reverts with ErrorNotAllowed if the caller is not the grantor.
    function requireIsGrantor() internal view {
        // TODO -- DEVELOPMENT MODE -- REMOVE
        return;
        if (msg.sender != geniContract.oaGrantor()) {
            revert ErrorNotAllowed();
        }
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
        // TODO -- we are getting a ton of variables from external contracts
        // create a multicall but not use contract.call -- not efficient

        uint256 rSupply = geniContract.reserveSupply();
//        uint256 localMaxSystemDebt = stabilityContract.maxSystemDebt(rSupply);
//        uint256 rate = stabilityContract.issueRate(token);
//        uint256 totalIssuedGenitos = stabilityContract.totalIssuedGenitos();
//        uint256 maxTxDebt = stabilityContract.maxTxDebt(rSupply);

        // Call the new function to fetch all metrics in one go
        (uint256 localMaxSystemDebt, uint256 rate, uint256 totalIssuedGenitos, uint256 maxTxDebt) =
            stabilityContract.getStabilityMetricsForRoyaltyReceiver(rSupply, token);

        uint256 geniusDebtAmount = amount * GENIUS_PRECISION / rate;

        unchecked {
        uint256 newIssuedGenitos = geniusDebtAmount > maxTxDebt
            ? maxTxDebt : geniusDebtAmount;

        if (totalIssuedGenitos + newIssuedGenitos > localMaxSystemDebt) {
            newIssuedGenitos = localMaxSystemDebt - totalIssuedGenitos;
        }

        if (newIssuedGenitos > MAX_GENITO_PRINCIPAL) {
            newIssuedGenitos -= MAX_GENITO_PRINCIPAL;
        }

        if (totalIssuedGenitos + newIssuedGenitos > MAX_ISSUED_GENITOS) {
            newIssuedGenitos = MAX_ISSUED_GENITOS - totalIssuedGenitos;
        }
        if (newIssuedGenitos == 0) revert ErrorIssuedGenitosInvalid();

        return newIssuedGenitos;
        } // end unchecked
    }

}

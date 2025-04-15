// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2023-2024. All Rights Reserved.
pragma solidity 0.8.26;

// TODO: Remix tests and gas reports to see how much less gas this shiz is :)
// The AssemblyERC20 has both the permit functionality and standard ERC20 items
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "./AssemblyERC20/AssemblyERC20.sol";
import "./Core.sol";

/*******************************************************************************
 *
 * @title Genius IQ Feature Token (GIFT)
 *
 * @dev The decimals of GIFT must be equal to the Genius Share Precision's
 * exponent.  If not, the GIFT token will have precision issues and unknown
 * consequences!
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
 ******************************************************************************/

// Developer's error with implementation
// TODO: remove this if we cannot find a way :(
error DevGiftPrecisionInvalid();

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract Gift is GeniusCore, AssemblyERC20 {
// TODO: DEVELOPMENT_MODE: remove this entire function {mintFree}
    function mintFree() external nonReentrant {
        if (DEVELOPMENT_MODE) {
            // Mints 12,987,555 GENI worth of GIFT
            unchecked {
                _mint(
                    msg.sender,
                    12987555 * GENIUS_PRECISION
                        * SHARE_PRECISION
                        / INITIAL_SHARE_RATE
                );
            }
        }
    }

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @notice Extracts the Genius from GIFT for minting Shares (via Miners),
     * and do note that only a maximum of 2^96-1 can be Redeemed within a single
     * transaction.
     *
     * @dev The Mining Contract must remove the {giftGenius} amount from the
     * Exiled Supply and into the Mining Supply!  Furthermore, any {giftGenius}
     * amount that was over the MINER_MAX_GENIUS will be refunded back into
     * the GIFT token.  Unfortunately, this results in the user quietly
     * incurring more of a GIFT premium than they realize!
     *
     * @param packed to save transaction overhead (gas)
     * @return genius the amount of Genius released from the shares.
     */
    function redeem(PackedGiftRedeem calldata packed)
// TODO: does this even need to be nonReentrant?
        external nonReentrant returns(uint64 genius)
    {
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }

        // STEP 1: get the base amount of Genius
        genius = uint64(giftGenius(packed.amount, packed.shareRate));
        if (genius == 0) {
            revert EGiftNotEnough();
        }

        // STEP 2: if the total Genius extracted from GIFT exceeds a Miner's
        // maximum permissible Genius, re-package the Genius amount (over the
        // max) back into GIFT.
        uint256 usedGift;
        if (genius > MINER_MAX_GENIUS) {
            genius = MINER_MAX_GENIUS;//uint64(MINER_MAX_GENIUS);

            // STEP 3: calculate how many shares are actually needed right now
            // to yield MINER_MAX_GENIUS.
// TODO: gas optimization: will it cost less to define outside of this scope?
// Who knows, maybe freeing the memory after the scope is a gas-able event while
// the alternative (freeing memory at the end of the transaction) charges no
// fee?  Not sure what magic Solidity has in this situation.
            unchecked {
                // PART A: reverse the GIFT premium
                usedGift = _baseGenius(
                        MINER_MAX_GENIUS * PHI_PRECISION
                            / (PHI_PRECISION - PHI_DIV_100),
                        packed.shareRate
                    )
                    // PART B: calculate the GIFT amount!
                    * SHARE_PRECISION / INITIAL_SHARE_RATE;
            }

            // NOTE: there is no need to mint the amount of GIFT used; we will
            // simply burn only the users amount of GIFT tokens that were used.
        }

        // FINALLY: BURN them shares!!  (Actually, burn the GIFT)
        _burn(packed.owner, usedGift == 0 ? packed.amount : usedGift);
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /**
     * @dev In 1,000 years, the maximum supply of non-virtual Genius possible
     * will be < 82.36 bits.  Therefore, the calculations below is a reasonable
     * maximum supply for GIFT.
     *
     * The maximum supply (supported) after 1,000 years (at the start of year
     * 1,001) is within 10 GENI less than:
     *
     *      6,156,838,621,137,860 GENI  (full units, not atomic units!)
     *
     * STEP 1: Get the Base Genius considering the maximum accounting values
     * base = 6,156,838,621,137,860 * GENIUS_PRECISION * MAX_SHARE_RATE
     *      / INITIAL_SHARE_RATE
     *
     * STEP 2: Convert to Shares (using the Share Rate of Day 1)
     * shares = base * SHARE_PRECISION / INITIAL_SHARE_RATE
     *
     *  = ~123.64 bits
     *  = 1.657016877e+37 (round up to ...8e+37)
     *  = 16,570,168,780,000,000,000,000,000,000,000,000,000
     *
     * @return max supply (a number that happily fits into 128 bits!)
     */
    function maxSupply() external pure returns(uint256 max) {
        max = 16570168780000000000000000000000000000;
    }

    /**
     * @dev Takes GENI token and turns it into Genius IQ Feature Token.  Genius
     * Miners can be minted from these tokens.  Allowed to be minted by anyone!
     * Miners created with GIFT tokens are required to be Advanced Miners.
     * @param _genius the number of Genius to exile for GIFT
     */
    function mint(uint256 _genius) external nonReentrant {
// TODO: test case:
// It should not be possible to mint an amount of GIFT that is less than the
// MIN_GIFT.  See if that can even be done with passing a small amount of GENI
// tokens to this function.
        _mintWithGenius(msg.sender, msg.sender, _genius);
    }

    /**
     * @dev Directly give GIFT to someone else :)
     * @param _from account will be funding the Genius
     * @param _to account will receive the GIFT
     * @param _genius is the amount of GENI to use for minting GIFT
     */
    function delegateMint(address _from, address _to, uint256 _genius)
// TODO: packed struct?
        external nonReentrant
    {
// TODO: if this is ever called from a Genius contract, we can avoid 1 CCC if
// this function is called from Miners :D <3
        _mintWithGenius(_from, _to, _genius);
    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    function name() public pure override returns(string memory) {
        // NOTE: If you change this value, you must change the value returned by
        // {_constantNameHash}.  See: {AssemblyERC20-_constantNameHash}.
        return "Genius IQ Feature Token";
    }

    function symbol() public pure override returns(string memory) {
        return "GIFT";
    }

    /**
     * @notice The amount of Genius that the GIFT contains.  Note that this
     * amount is constantly decaying as the Share Rate increases over time!  The
     * Dapp can use this function to give the end user an estimate on how much
     * Genius they will receive from the GIFT.
     *
     * @param _giftAmount of GIFT -- this is not allowed to be >128 bits
     * @param _shareRate right now
     * @return genius token amount to be expected upon redeeming the GIFT now
     */
    function giftGenius(uint256 _giftAmount, uint256 _shareRate)
        public pure returns(uint256 genius)
    {
// TODO -- the math in the notes is not the math in the calculation --order matters. Please confirm/recalculate overflow poss
// TODO: research
// WHAT IS THE MAXIMUM GIFT TOKEN AMOUNT???  Should be enforced within this contract so that there are
// no overflows...

        // Overflow not possible:
        // Max value = (2^128-1) * INITIAL_SHARE_RATE --> ~169.3 bits
        //      / SHARE_PRECISION * INITIAL_SHARE_RATE --> ~150.7 bits
        //      / MAX_SHARE_RATE * (PHI_PRECISION - PHI_DIV_100) --> ~176.3 bits
//        unchecked {
//// TODO: gas optimization -- simplify calculation
//            genius = _amount * INITIAL_SHARE_RATE / SHARE_PRECISION
//                // STEP 2: calculate the amount of Genius after decay
//                * INITIAL_SHARE_RATE / _shareRate
//                // STEP 3: remove the GIFT premium from the Genius calculation
//                * (PHI_PRECISION - PHI_DIV_100) / PHI_PRECISION;
//        }

        // Overflow not possible:
        // Max value = (2^64-1) * (2^82.51) * (10^27) --> ~236.2 bits
        // Divided by (2^64-1) * (10^27) * (10^18) --> ~213.5 bits
// TODO -- review, as this was assumed to be newer during a merge
// Previous:
//        unchecked {
//            genius = _giftAmount * INITIAL_SHARE_RATE / SHARE_PRECISION
//                // STEP 2: calculate the amount of Genius after decay
//                * INITIAL_SHARE_RATE / _shareRate
//                // STEP 3: remove the GIFT premium from the Genius calculation
//                * (PHI_PRECISION - PHI_DIV_100) / PHI_PRECISION;
//        }
        unchecked {
            genius = _giftAmount * INITIAL_SHARE_RATE_POW_2
                * (PHI_PRECISION - PHI_DIV_100)
                / (_shareRate * PHI_PRECISION * SHARE_PRECISION);
        }
    }

// TODO: organize functions by Dev Template :)

    /**
     * @notice The minimum amount of Genius Shares that the end user can expect
     * to receive right now for their Miner.
     * @param _amount of GIFT tokens
     * @param _shareRate must be set to the current Share Rate in order to get
     * the amount of Genius Shares when the user redeems this GIFT now.  Dapp
     * will call Miners#shareRate to get the current Share Rate.
     * @return _shares of Genius
     */
    function shares(uint256 _amount, uint256 _shareRate)
        external pure returns(uint256 _shares)
    {
        unchecked {
            // Overflow not possible:
            // Max Value = (2^128-1) * SHARE_PRECISION --> ~187.8 bits
            _shares = giftGenius(_amount, _shareRate) * SHARE_PRECISION
                / _shareRate;
        }
    }

    /**
     * @notice Calculates the Base Genius from Today's Share Rate
     * @dev The maximum return value will be < 147 bits
     * @param _genius is Today's Genius amount
     * @return base the Original amount of Genius (on Day 1) before decaying
     */
    function _baseGenius(uint256 _genius, uint256 _shareRate)
        internal pure returns(uint256 base)
    {
        unchecked {
            // Overflow not possible!  Using the GENI max non-virtual supply of
            // 2^83.36 (within 1,000 years), the maximum value is...
            // Max Value = 2^82.36 * (2^64-1) (MAX_SHARE_RATE) --> ~146.4 bits
            base = _genius * _shareRate / INITIAL_SHARE_RATE;
        }
    }

    /**
     * @dev For more performance, override to return the constant value of
     * `keccak256(bytes(name()))` if `name()` will never change.
     */
    function _constantNameHash() internal pure override returns(bytes32 r) {
        // Based on name() returning "Genius IQ Feature Token"
        r = 0x5b163e5336f9a10f72db5c81dab486de0f9d3dc25fdde4ee0f222f990b9ec039;
    }

    /**
     * @dev `msg.sender` exiles their own tokens so that `_receiver`
     * receives them :)
     * @param _from account will be funding the Genius
     * @param _to account will receive the GIFT
     * @param _genius is the amount of GENI to use for minting GIFT
     */
    function _mintWithGenius(
        address _from,
        address _to,
        uint256 _genius
    ) internal {
// TODO: unit test:
// verify that someone cannot get a miner with more than the max Genius
// permitted to be encapsulated by a Miner.

        // STEP 1: Exile their Genius!
        _v2genius.exile(_from, _genius);

// TODO: mintNft for people who tokenize shares? ;D  give the GIFT that keeps
// on GIFT'ing ...
// ...if we don't do this, then we can probably remove "GeniusCore" declaration
//        _v2nftController.mintNft();

        // STEP 2: Calculate the amount of GIFT tokens!
        // Overflow not possible:
        // Max Value = _baseGenius(82.36, MAX_SHARE_RATE) --> ~146.5 bits
        //      * SHARE_PRECISION --> ~206.3 bits
        unchecked {
            _mint(
                _to,
                _baseGenius(_genius, _v2miners.shareRate()) * SHARE_PRECISION
                    / INITIAL_SHARE_RATE
            );
        }
    }
}

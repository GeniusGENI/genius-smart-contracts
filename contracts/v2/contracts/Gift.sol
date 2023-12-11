// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;

// TODO: Remix tests and gas reports to see how much less gas this shiz is :)
// The AssemblyERC20 has both the permit functionality and standard ERC20 items
import "./AssemblyERC20/AssemblyERC20.sol";
import "./Core.sol";

/*******************************************************************************
 *
 * Genius IQ Feature Token
 *
 * This contract mints inactive Genius shares as an ERC20.  The shares are
 * considered inactive, but once they are burned, a Genius Miner will be created
 * from the Miners contract.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

// TODO: if this contract is SMALL ENOUGH, we could embed it into the Mining
// contract.  But wait, if we do that...
//
// doesn't it then require us to expose the Mining functionality?  That may not
// be permitted by Genius leadership... and if that is the case, then this should
// remain as a separate contract :|
contract Gift is GeniusCore, AssemblyERC20 {
    /***************************************************************************
     *
     * Event Logging
     *
     **************************************************************************/

    event Exiled(address account, uint64 genius);
    event Extracted(address account, uint64 genius);

// TODO: DEVELOPMENT_MODE: remove this entire function {mintFree}
    function mintFree() external nonReentrant {
        if (DEVELOPMENT_MODE) {
            // Mints 12,987,555 GENI worth of GIFT
            _mint(msg.sender, 12987555 * GIFT_PRECISION / INITIAL_SHARE_RATE);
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
     * @dev Extracts the Genius from GIFT for minting Shares (via Genius Miner)
     * @param packed to save transaction overhead (gas)
     * @return genius the amount of Genius released from the shares.
     */
    function extractGenius(PackedGiftExtractGenius calldata packed)
        external nonReentrant returns(uint64 genius)
    {
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }

        // STEP 1: BURN them shares!!
        _burn(packed.owner, packed.amount);

        // STEP 2: Calculate the amount of Genius, minus the premium :)
// TODO: Jose: if this fails, try MIN_GIFT + 1 ... keep trying until something
// yields a value.  I have a feeling that the precision difference between GENI
// (10^9) and GIFT (10^18) may have something to do with this =X  Maybe not...
        if (packed.amount < MIN_GIFT) {
            revert EGiftNotEnough();
        }
        genius = baseGenius(packed.amount);

// TODO: where do we do this?  the mining contract?
// Remove the GIFT token premium from the Genius amount.  This amount
// remains in the Exiled supply indefinitely.
        emit Extracted(packed.owner, genius);
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /**
     * @dev Calculates the minimum number of Shares that the end user will
     * receive for burning their GIFT.
     * @param _amount of GIFT tokens
     * @param _shareRate is an important factor in determining the base shares
     */
    function baseShares(uint256 _amount, uint256 _shareRate)
        external pure returns(uint256 shares)
    {   
        shares = baseGenius(_amount) * SHARE_PRECISION / _shareRate;
    }

    /**
     * @dev Takes GENI token and turns it into Genius IQ Feature Token.  Genius
     * Miners can be minted from these tokens.  Allowed to be minted by anyone!
     * Miners created with GIFT tokens are required to be Advanced Miners.
     * @param _genius the number of Genius to exile for GIFT
     */
    function mint(uint256 _genius) external nonReentrant {
        _externalMint(msg.sender, _genius);
    }

// TEST: can we save gas by using a packed struct?
//    struct PackedGiftDelegateMint {
//        address receiver;
//        uint64 genius;
//    }

    /**
     * @dev give GIFT to someone else :)
     * @param _receiver will get the GIFT
     * @param _genius is the amount of GENI to use for this
     */
    function delegateMint(address _receiver, uint256 _genius)
        external nonReentrant
    {
// TEST: test that an external contract can reasonably use this {delegateMint}
// to create GIFTs for others :)
        _externalMint(_receiver, _genius);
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
     * @dev Calculates the base amount of Genius the end user's Miner will
     * encapsulates for burning their GIFT.
     */
    function baseGenius(uint256 _amount) public pure returns(uint64 genius) {
        // Overflow not possible w/ _amount 0 through type(uint256).max
        unchecked {
            genius = uint64(
                // Calculate the base amount of Genius for the Miner
                _amount * INITIAL_SHARE_RATE / SHARE_PRECISION
                // and remove the phee of PHI_DIV_100 :)
                 * (PHI_PRECISION - PHI_DIV_100) / PHI_PRECISION
            );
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
     * @param _receiver will get the GIFT
     * @param _genius is the amount of GENI tokens
     */
    function _externalMint(address _receiver, uint256 _genius) internal {
        if (_genius > MINER_MAX_GENIUS) {
            revert EMaxGenius();
        }
// TEST: verify that someone cannot get a miner with more than the max Genius
// permitted to be encapsulated by a Miner.
        // STEP 1: Exile their Genius!
        _v2genius.exile(msg.sender, _genius);
// TODO: mintNft for people who tokenize shares? ;D  give the GIFT that keeps
// on GIFT'ing ...
//        _v2nftController.mintNft();

        // STEP 2: Calculate the original amount of IQ Shares with this amount
        // of Genius and mint them! :)
        _mint(_receiver, _genius * GIFT_PRECISION / INITIAL_SHARE_RATE);
        emit Exiled(msg.sender, uint64(_genius));
    }
}

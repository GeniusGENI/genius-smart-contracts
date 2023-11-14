// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;

// TODO: consider the weight *only* being done by the Miner's SHARES ...since
// *time* is a valuable weighted resource for Miners.  However, do note that for
// certain functions, such as Settle Genius Credit, it is not possible to factor
// in the amount of time for the weight of the amount of Genius, alone.
//
// For example, to determine the weight by a Genius amount that is not related
// to a Miner's commitment period of Promise Days, such as when Settling Genius
// Credit and determining the "weight" of that credit, we can convert the amount
// of Genius to Shares by using a standard function -- such as the function:
//
// {_calculateEffectiveGenius}
//
// This is a pure function that is currently declared in the Miners contract,
// yet it could be declared in the public Genius Library file, instead.
//
// NOTE: the Miners contract has the {proofOfBenevolence} function that also
// uses the Genius amount, without a known amount of Shares or Promise Days, to
// calculate the weight.  It is acceptable to modify the Miner amount by the
// current share rate.
//
// Over time, using this conversion will guarantee that the weight of the amount
// of Genius is *large*.  However, the Settle Genius Credit function only uses
// the weight to determine the likelihood of minting a Genius NFT, which does
// not directly affect or alter Genius's tokenomics.  Therefore, artificially
// modifying the Genius amount to become an artificial Genius Share amount is
// acceptable.

/*******************************************************************************
 *
 * Miner Weight
 *
 * All data and calculations necessary for managing and calculating the Mining
 * population's weight.  Weight can be calculated by the number of Shares and/or
 * the amount of Genius held by the miner.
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

contract WeightedByShares {

    function shareWeight(uint256 shares) public view returns(uint256 weight) {
        weight = 500;
    }
}

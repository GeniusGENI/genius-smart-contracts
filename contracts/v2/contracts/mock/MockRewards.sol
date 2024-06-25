// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.23;

import "../Rewards.sol";

/*******************************************************************************
 *
 * MockRewards Contract
 *
 * This contract is used for testing and mocking the functionalities of the
 * Rewards contract. It includes additional functions to test internal logic.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE ERRORS SPECIFIC TO THIS CONTRACT
 *
 * Only put errors here if there is a reason to not show these errors to the
 * public, such as Migration errors or errors that specifically refer to Genius
 * "version 1" or "version 2". Genius v1 errors will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE INTERFACES SPECIFIC TO THIS CONTRACT
 *
 * Only put interfaces here if there's a reason to not show the interface data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1. Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE CONSTANTS SPECIFIC TO THIS CONTRACT
 *
 * Only put constants here if there's a reason to not show the constant data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1. Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * CONTRACT IMPLEMENTATION
 *
 ******************************************************************************/

contract MockRewards is Rewards {
    /***************************************************************************
     *
     * Contract Construction
     *
     **************************************************************************/

    constructor() Rewards() {
        // MockRewards constructor
    }

    /***************************************************************************
     *
     * GENIUS CONTRACTS
     *
     * TODO: remove this comment line after reading: append name with v1/v2
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
    // TODO: Only during development will these contracts remain as public.
    // After the QA phrase is complete, these contracts will become internal again.

    // Genius v2 -- should be internal. If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
    // TODO: Only during development will these contracts remain as public.
    // After the QA phrase is complete, these contracts will become internal again.

    /***************************************************************************
     *
     * Event Logging
     * TODO: is it possible to put events into the Genius Library? This will
     * allow us to publicize all events. Then again, maybe that's not a good
     * idea for people to use our events...? Could it mess with our UIs
     *
     **************************************************************************/

    /***************************************************************************
     *
     * Storage Data Structures
     *
     **************************************************************************/

    /***************************************************************************
     *
     * Memory Data Structures
     *
     **************************************************************************/

    /***************************************************************************
     *
     * LEGACY
     * GENIUS V1 STATE DATA
     * --> These will all be deprecated
     *
     * TODO: delete this line after reading this: if there is no Genius v1 state
     * data, such as with brand new contracts or Genius v2-only contracts, then
     * this comment block is useless and should be removed entirely.
     *
     * The purpose of this coding section is to help with converting the Genius
     * v1 contract to a Genius v2 contract. We should organize the code so that
     * we are completely aware of which state data will *only* remain as Genius
     * v1. Once we are done with the contract, all state variables under this
     * section can be removed to lessen the contract byte size.
     *
     **************************************************************************/

    /***************************************************************************
     *
     * PUBLIC ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1. Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    // Data that appears in both Genius v1 and v2

    // Genius v1

    // Genius v2

    /***************************************************************************
     *
     * INTERNAL ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1. Compatibility does not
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
     * section. If this contract is not abstract, do not implement private
     * members, and remove this comment block!
     *
     **************************************************************************/

    /***************************************************************************
     *
     * FUNCTION MODIFIERS
     *
     **************************************************************************/

    /***************************************************************************
     *
     * GRANTOR OR CONTRACT-PRIVILEGED EXTERNAL FUNCTIONALITY
     *
     **************************************************************************/

    /***************************************************************************
     *
     * EXTERNAL VIEWS only for the UI (not internal, not public)
     *
     **************************************************************************/

    /**
     * @dev Returns the current Genius Day
     */
    function currentGeniusDayMock()
        external view returns(uint256)
    {
        return currentGeniusDay();
    }

    /***************************************************************************
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     **************************************************************************/

    /**
     * @dev Checks if shares can be released for a given miner
     * @param miner The miner storage data
     * @return True if shares can be released, false otherwise
     */
    function canReleaseSharesMock(LibGenius.MinerStorage memory miner)
        external view returns(bool)
    {
        return _canReleaseShares(miner);
    }

    /**
     * @dev Checks if a forced shutdown can be performed for a given miner
     * @param owner The address of the miner owner
     * @param miner The miner storage data
     * @return True if forced shutdown can be performed, false otherwise
     */
    function canForceShutdownMock(address owner, LibGenius.MinerStorage memory miner)
        external view returns (bool)
    {
        return _canForceShutdown(owner, miner);
    }

    /**
     * @dev Logs capped gross rewards
     * @param rewards The rewards amount
     * @return capped The capped rewards
     */
    function logCapGrossRewardsMock(uint256 rewards)
        external pure returns(uint72 capped)
    {
        return _logCapGrossRewards(rewards);
    }

    /**
     * @dev Calculates late end mining penalties
     * @param geniusDay The current Genius day
     * @param promiseEndDay The promise end day
     * @param principal The principal amount
     * @param penalties The penalties amount
     * @param policy The policy boolean
     * @return The calculated penalties
     */
    function penaltiesLemMock(
        uint256 geniusDay,
        uint256 promiseEndDay,
        uint256 principal,
        uint256 penalties,
        bool policy
    ) external pure returns (uint256) {
        return _penaltiesLem(
            geniusDay,
            promiseEndDay,
            principal,
            penalties,
            policy);
    }

    /**
     * @dev Checks if a miner meets the criteria for ending
     * @param miner The miner end results data
     * @param cgd The current Genius day
     * @param premiumNow The current premium level
     * @return True if miner meets the criteria, false otherwise
     */
    function checkMinerForEndMock(
        LibGenius.MinerEndResults memory miner,
        uint256 cgd,
        uint256 premiumNow
    ) external pure returns(bool) {
        return _checkMinerForEnd(
            miner,
            cgd,
            premiumNow);
    }

    /***************************************************************************
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     **************************************************************************/

    /***************************************************************************
     *
     * INTERNAL FUNCTIONALITY
     *
     **************************************************************************/

    /***************************************************************************
     *
     * PRIVATE FUNCTIONALITY -- Abstract Contracts ONLY!!!
     *
     * For abstract contracts, the private functionality will be within their
     * very own section. If this contract is not abstract, do not implement
     * private functions, and remove this comment block!
     *
     **************************************************************************/
}

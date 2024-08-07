// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;

/*******************************************************************************
 *
 * Genius Contract Name Here
 *
 * Explanation of the purpose of this contract.
 *
 ******************************************************************************/

contract MockTrustee {
    /***************************************************************************
     *
     * Contract Construction: will always go at the top of the contract!
     *
     **************************************************************************/

    constructor() {
       // Set version 1 contracts (if applicable)
       // Set version 2 contracts
    }

    /***************************************************************************
     *
     * EVENT LOGGING
     *
     **************************************************************************/

    /***************************************************************************
     *
     * STORAGE DATA STRUCTURES
     *
     **************************************************************************/
    uint256 private autoAcceptResponse;

    /***************************************************************************
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     **************************************************************************/

    /**
     * @dev Allows setting the auto accept response that will be returned by
     * `autoAcceptTrust`.
     * @param response The value to set as the response.
     */
    function setAutoAcceptResponse(uint256 response) external {
        autoAcceptResponse = response;
    }

    /**
     * @dev Ask a Trustee contract to automatically accept its assignment for
     * all of an Owner's Miners.
     * @param _owner The owner address to be passed for auto-acceptance.
     * @return status is the resulting status of the Trust's decision.
     */
    function autoAcceptTrust(address _owner)
        external view returns(uint256)
    {
        // Return the pre-set autoAcceptResponse value.
        return autoAcceptResponse;
    }

    /***************************************************************************
     *
     * INTERNAL FUNCTIONALITY
     *
     **************************************************************************/

    /***************************************************************************
     *
     * PRIVATE FUNCTIONALITY -- Abstract Contracts ONLY!!!
     *
     **************************************************************************/
}

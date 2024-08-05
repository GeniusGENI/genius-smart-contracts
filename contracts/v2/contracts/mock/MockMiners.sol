// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
import "../Miners.sol";

/*******************************************************************************
 *
 * Genius Contract Name Here
 *
 * Explanation of the purpose of this contract.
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

contract MockMiners is Miners {
    /***************************************************************************
     *
     * Contract Construction: will always go at the top of the contract!
     *
     * Remove this comment block.  It is not necessary :)
     *
     **************************************************************************/

    constructor() {
       // Set version 1 contracts (if applicable)

       // Set version 2 contracts
    }

    /***************************************************************************
     *
     *
     * [ERC/EIP Name] Abstract
     * TODO: remove this comment after you have read this note!  The purpose of
     * this section is to implement anything SPECIFIC (or overriding) in regard
     * to the abstract that the contract implements.
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     * TODO: remove this comment line after reading: append name with v1/v2
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.

    /***************************************************************************
     *
     *
     * EVENT LOGGING
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * STORAGE DATA STRUCTURES
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * MEMORY DATA STRUCTURES
     *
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

    // Data that appears in both Genius v1 and v2

    // Genius v1

    // Genius v2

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
     * GRANTOR(S) PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * ECOSYSTEM CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * GENIUS EDITION NFT ABILITIES
     * And any GENFT Ability, such as the NFT Controller's Base Abilities.
     *
     * Public Manual:
     *      https://geni.to/nft-guide
     *
     * All abilities have a...
     *      Phrase: the word to "call" to activate the ability.  This is the
     *          function name :)
     *      Effect: the result of calling the Phrase.
     *      Target: the thing that is effected by the Effect.  Base abilities
     *          can only affect the following targets: Royalty Receiver, Token,
     *          and Genius Miner.
     *      Cost: the number of (current edition) NFTs that will be sent to the
     *          incinerator to call the Phrase and reach the desired Effect.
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
     * @notice Updates the miner storage with new data.
     * @param _owner The address of the miner's owner.
     * @param _key The key associated with the miner.
     * @param _newMinerStorage The new MinerStorage structure to update.
     */
    function updateMinerStorageMock(
        address _owner,
        uint256 _key,
        LibGenius.MinerStorage calldata _newMinerStorage
    ) external {
        // Update the minerStorage mapping with the new data
        minerStorage[_owner][_key] = _newMinerStorage;
    }

    function removeMinerStorageMock(
        bool _decreasePopulation,
        address _owner,
        uint256 _key,
        LibGenius.MinerStorage memory miner
    ) external {
        _removeMinerStorage(
            _decreasePopulation,
            _owner,
            _key,
            miner
        );
    }

    /**
     * @dev Dev function to access _v2trust.auctionMiningTransfer
     * @param _param MinerOwnerKey, where `reserved` bits contain Share flags:
     *      bits[31:16] is the receiver's Miner Share
     *      bits[15:0] is the owner's Miner Share
     * @param _receiver is the account that will receive ownership of new miner
     * @return nextMinerKey for the receiver's Miner
     */
    function auctionMiningTransferDirectMock(
        LibGenius.MinerOwnerKey calldata _param,
        address _receiver
    ) external returns(uint24 nextMinerKey) {
        return _v2trust.auctionMiningTransfer(_param, _receiver);
    }

    /**
     * @dev Dev function to access _v2trust.newMiner
     * @param _param is the MinerOwnerKey, where `reserved` bits are:
     *      bits[1:0] TRUST_
     * @param _miner is the new Miner
     * @return minerKey is the next key assigned to reference the Miner
     */
    function newMinerDirectMock(
        LibGenius.PackedAbilitySetTrust calldata _param,
        LibGenius.MinerStorage memory _miner
    ) external returns(uint256 minerKey) {
        return _v2trust.newMiner(_param, _miner);
    }

    /**
     * @dev Used only when creating a Miner or switching the Miner's WAIT_TRUST
     * from ON to OFF.
     * @param _miner is the Miner's data
     * @param _param is all of the user's (UI/dapp) parameters for Trustee info
     */
    function setTrustees(
        LibGenius.MinerStorage memory _miner,
        LibGenius.PackedAbilitySetTrust calldata _param
    ) external returns(uint256 minerKey) {
        return _v2trust.newMiner(_param, _miner);
    }

    /***************************************************************************
     *
     *
     * PUBLIC ACCESS FUNCTIONALITY for the user and this contract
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

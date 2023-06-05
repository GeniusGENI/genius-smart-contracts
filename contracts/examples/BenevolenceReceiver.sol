// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

// NOTE: your contract that calls the Benevolence Receiver contract will want to
// use this interface.
//interface IBenevolenceReceiver {
//    function benevolence(
//        address account,
//        uint256 amount,
//        uint256 weight,
//        uint256 params
//    ) external;
//}


contract BenevolenceReceiver is ERC20, ReentrancyGuard {
    error ErrorUnauthorizedSender();

    // Set the exclusive contract that is authorized to use the Benevolence
    // Receiver.  This is an important security measure.  The example here is
    // merely an example, and it is not known whether this address actually
    // exists.
    address public constant AUTHORIZED_SENDER =
        0x888844444444c1a66f394025ac839a5352468888;

    event BenevolenceReceived(
        // NOTE: you may want to emit this if multiple contracts can be
        // authorized to call the benevolence function within this contract.
        //address caller,
        address account,
        // the token amount / weight
        uint256 amount,
        uint256 weight,
        uint256 params
    );

    /**
     * @notice  we will allow any contract to mint onto this token.
     *          that will be pretty messy... in the real world, we should have
     *          a list of approved contracts that can migrate to this contract.
     */
    constructor() ERC20("Benevolence", "BEN") {}

    /**
     * @param account  beneficiary of this benevolence
     * @param amount   token amount
     * @param weight   weight, based on token amount
     * @param params   256-bit-packed parameters that can dynamically change
     *                 the functionality of 'benevolence'.
     */
    function benevolence(
        address account,
        uint256 amount,
        uint256 weight,
        uint256 params
    ) external nonReentrant {
        if (msg.sender != AUTHORIZED_SENDER) {
            revert ErrorUnauthorizedSender();
        }

        _mint(account, amount);
        emit BenevolenceReceived(
            // NOTE: only use the msg.sender if multiple addresses are allowed
            // to call this benevolence function.
            //msg.sender,
            account,
            amount,
            weight,
            params
        );
    }
}

pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";



contract Genius is ERC20, AccessControl {


    // Origin Address Wallet
    address originAddress;
    address originAccount;
    // OA Role
    bytes32 public constant OA_ROLE = keccak256("OA_ROLE");

    constructor(address _originAddress, address _originAccount) ERC20("Genius", "GENI") {
        originAddress = (_originAddress);
        originAccount = (_originAccount);
        _grantRole(OA_ROLE, msg.sender);
    }
    // Change current OA address / Must be the current OA to run this function
    function changeOA(address _originAddress) public onlyRole(OA_ROLE) {
        originAddress = _originAddress;
    }
    // Change OA Account
    function changeOAAccount(address _originAccount) public {
        originAccount = _originAccount;
        _grantRole(OA_ROLE, msg.sender);
    }    

    // Returns the Active OA
    function activeOAAddress() public view returns(address) {
        return originAddress;
    }

    function activeOAAccount() public view returns(address) {
        return originAccount;
    }

}

    



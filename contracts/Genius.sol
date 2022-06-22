pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";



contract Genius is ERC20, AccessControl {


    // Origin Address Wallet
    address originAccountPrivileged;
    address originAccount;
    // OA Role
    bytes32 public constant OA_ROLE = keccak256("OA_ROLE");

    constructor(address _originAccountPrivileged, address _originAccount) ERC20("Genius", "GENI") {
        originAccountPrivileged = (_originAccountPrivileged);
        originAccount = (_originAccount);
        _grantRole(OA_ROLE, msg.sender);
    }

    // Change current Oa address / Must be the current OA to run this function
    function changeOa(address _originAccount) public onlyRole(OA_ROLE) {
        originAccount = _originAccount;
    }

    // Change Oa Account / Grants OA_ROLE to run changeOa function
    function changeOaAccount(address _originAccountPrivileged) public {
        originAccountPriviledged = _originAccountPrivileged;
        _grantRole(OA_ROLE, msg.sender);
    }    

    // Returns the Active Oa
    function activeOaAccountPrivileged() public view returns(address) {
        return originAccountPrivileged;
    }

    function activeOaAccount() public view returns(address) {
        return originAccount;
    }

}

    



pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";


contract Genius is ERC20 {


    // Origin Address Wallet
    address originAccountPrivileged;
    address originAccount;
    // OA Role
    
    constructor(address _originAccountPrivileged, address _originAccount) ERC20("Genius", "GENI") {
        originAccountPrivileged = (_originAccountPrivileged);
        originAccount = (_originAccount);
    }

    // Change current Oa address / Must be the current OA to run this function
    function changeOa(address _originAccount) public {
        require(msg.sender == originAccountPrivileged, "The sender is not approved to change origin address");
        originAccount = _originAccount;
    }

    // Change Oa Account / Grants OA_ROLE to run changeOa function
    function changeOaAccount(address _originAccountPrivileged) public {
        originAccountPrivileged = _originAccountPrivileged;
    }    

    // Returns the Active Oa
    function activeOaAccountPrivileged() public view returns(address) {
        return originAccountPrivileged;
    }

    function activeOaAccount() public view returns(address) {
        return originAccount;
    }

}

    



pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";


contract Genius is ERC20 {



    struct NewAuction {
        uint minerId;
        uint SPNR;
        uint startingBid;
    } 


    mapping(uint => NewAuction) public auctionStore;


    // Origin Address Wallet
    address originAccountPrivileged;
    address originAddress;

    // OA Role
    constructor(address _originAccountPrivileged, address _originAddress) ERC20("Genius", "GENI") {
        originAccountPrivileged = (_originAccountPrivileged);
        originAddress = (_originAddress);
    }

    // Change current Oa address / Must be the current OA to run this function
    function changeOa(address _originAddress) public {
        require(msg.sender == originAccountPrivileged, "The sender is not approved to change origin account");
        originAddress = _originAddress;
    }

    // Change Oa Account / Grants OA_ROLE to run changeOa function
    function changeOaAccount(address _originAccountPrivileged) public {
        originAccountPrivileged = _originAccountPrivileged;
    }    

    // Transfer Auction
    function beginTransferAuction(uint _minerId) public {
        
    }

    // Bid Auction
    function bidAuction(uint _auctionId) public {
        require();
        require(startingBid > 0, "");
    }

    // Returns the Active Oa
    function activeOaAccountPrivileged() public view returns(address) {
        return originAccountPrivileged;
    }

    function activeOaAccount() public view returns(address) {
        return originAccount;
    }

}

    



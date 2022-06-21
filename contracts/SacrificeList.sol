pragma solidity ^0.8.4;

contract sacrificeList {
    uint32 public maxSacrificedAddresses;

    mapping(address => bool) public sacrificedAddresses;

    uint32 public numAddressesSacrificed;

    constructor(uint32 _maxSacrificedAddresses) {
        maxSacrificedAddresses = _maxSacrificedAddresses;
    }

     function addAddressToSacrificeList() public {

        require(!sacrificedAddresses[msg.sender], "Sender has already been sacrificed");
        require(numAddressesSacrificed < maxSacrificedAddresses, "More addresses cant be added, limit reached");

        sacrificedAddresses[msg.sender] = true;
        numAddressesSacrificed += 1;
    }

}

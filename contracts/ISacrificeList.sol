 pragma solidity ^0.8.4;

 
 interface ISacrificeList {
     function sacrificedAddresses(address) external view returns (bool);
 }
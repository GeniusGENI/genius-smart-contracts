pragma solidity ^0.8.4;

contract Test{

    struct TestStruct {
        address owner;
        uint balance;
        uint number;
    }

    mapping(uint => TestStruct[]) public testMapping;
    
    constructor () {
        
    }
} 
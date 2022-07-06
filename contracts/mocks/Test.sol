pragma solidity ^0.8.4;

contract Test {
    struct TestStruct {
        address owner;
        uint256 balance;
        uint256 number;
    }

    mapping(uint256 => TestStruct[]) public testMapping;

    constructor() {}
}

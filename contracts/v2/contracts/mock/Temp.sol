// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import "../AssemblyERC20/AssemblyERC20.sol";

contract Temp {

//    function gasTest(uint256 x) external returns (bool){
//        return x > 0;
//    }

//    function gasTest(uint256 x) external returns (bool){
//        return x == 0;
//    }
//
//    function gasTest(uint256 x) external returns (bool){
//        return x != 0;
//    }
//

// NOTE -- we do not want to restrict this to view or pure because we want it to incur gas
    function gasTest(uint256 x) external returns (bool){
        return x >= 0;
    }
//

}

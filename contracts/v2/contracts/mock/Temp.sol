// SPDX-License-Identifier: MIT
pragma solidity 0.8.4;

import "hardhat/console.sol";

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
    function gasTest(uint256 x) external {
        uint256 gasStart = gasleft();

        // Placeholder for function logic
        // Your function logic here

        uint256 gasUsed = gasStart - gasleft();
        uint256 gasPrice = tx.gasprice; // The gas price of the current transaction
        uint256 totalCost = gasUsed * gasPrice;

        console.log("\n\ngasPrice: ");
        console.log(gasPrice);
        console.log("gasUsed: ");
        console.log(gasUsed);
        console.log("totalCost: ");
        console.log(totalCost);
    }
//
//
//    function fullGasRefund() external {
//        uint256 baseGas = 0;
//        uint256 gasStart = gasleft();
//
//        // Placeholder for function logic
//        // Your function logic here
//
//        uint256 gasUsed = baseGas + gasStart - gasleft();
//        uint256 gasPrice = tx.gasprice; // The gas price of the current transaction
//        uint256 totalCost = gasUsed * gasPrice;
//
//        // help me here. Send ETH to msg.sender. use totalCost
//
//        console.log("\n\ngasPrice: ");
//        console.log(gasPrice);
//        console.log("gasUsed: ");
//        console.log(gasUsed);
//        console.log("totalCost: ");
//        console.log(totalCost);
//    }

    event GasRefunded(address indexed user, uint256 amount);

    function fullGasRefund() external {
        uint256 baseGas = 34533; // Base transaction gas cost
        uint256 gasStart = gasleft();

        // Placeholder for function logic
        // Your function logic here

        uint256 gasUsed = baseGas + gasStart - gasleft();
        uint256 gasPrice = tx.gasprice; // The gas price of the current transaction
        uint256 totalCost = gasUsed * gasPrice;

        // Send ETH to msg.sender
        (bool success, ) = msg.sender.call{value: totalCost}("");
        require(success, "Refund transfer failed");

        // Emit event for logging
        emit GasRefunded(msg.sender, totalCost);

        // Log values
        console.log("\n\ngasPrice: ", gasPrice);
        console.log("gasUsed: ", gasUsed);
        console.log("totalCost: ", totalCost);
    }

    // Receive function to accept ETH
    receive() external payable {}


}

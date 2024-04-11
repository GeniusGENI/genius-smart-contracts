const { MerkleTree } = require("merkletreejs");
const keccak256 = require("keccak256");
const { ethers } = require("hardhat");

const genMTree = (data) => {
  result = Object.keys(data).map(
    (key) =>
      ethers.utils
        .solidityKeccak256(["address", "uint256"], [key, data[key].toString()])
        .substr(2),
    "hex"
  );

  tree = new MerkleTree(result, keccak256, { sortPairs: true });

  const root = tree.getHexRoot();
  // verify
  result.forEach((leaf, index) => {
    const proof = tree.getHexProof(leaf);
    if (!tree.verify(proof, leaf, root)) console.log(leaf);
  });

  return [root, tree];
};

const format = (amount, dec) => {
  return Number(Number(ethers.utils.formatUnits(amount, dec)).toFixed(6));
};

const parse = (amount, dec) => {
  return ethers.utils.parseUnits(amount.toString(), dec);
};

// get a random key from our address: amount pairs
const randomAddress = (obj) => {
  var keys = Object.keys(obj);
  const r = (keys.length * Math.random()) << 0;
  const key = keys[(keys.length * Math.random()) << 0];
  const amount = obj[key].toString();
  const leaf = Buffer.from(
    ethers.utils
      .solidityKeccak256(["address", "uint256"], [key, amount])
      .substr(2),
    "hex"
  );
  return { leaf, address: String(key), amount };
};

const beginCollateral = async (stabilityPoolContract, collateralToBegin) => {
  for (const {address, rate} of collateralToBegin) {
    if (address && rate) {
      await stabilityPoolContract.beginCollateral(address, rate);
      console.log("beginCollateral", address, rate);
    }
  }
}

// Note: this currently doesn't have two separate attributes for advanced and basic, but can function as that
//class FibonacciStorage {
//  constructor(initialArray = null) {
//    this.stepSizes = [1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584, 4181];
//    this.PpsStorage = {};
//
//    // Initialize PpsStorage with the initial array for step size 1, if provided
//    if (initialArray) {
//      this.PpsStorage[1] = initialArray;
//    } else {
//      this.PpsStorage[1] = new Array(10000).fill(1);
//    }
//
//    // Fill in the other step sizes
//    this.fillArrays();
//    for (let i = 0; i < 5; i++) {
//        console.log(this.PpsStorage[2][i]);
//    }
//
//  }
//
//    fillArrays() {
//        this.stepSizes.forEach((stepSize, index) => {
//            if (stepSize !== 1) { // Skip the first step size since it's already initialized
//                const maxIndex = Math.floor(10000 / stepSize);
//                this.PpsStorage[stepSize] = new Array(maxIndex + 1).fill(0);
//                for (let i = 0; i <= maxIndex; i++) {
//                    if (stepSize === 2) {
//                        this.PpsStorage[stepSize][i] = 2 * this.PpsStorage[1][i];
//                    } else {
//                        const prevStep1 = this.stepSizes[index - 1];
//                        const prevStep2 = this.stepSizes[index - 2];
//                        this.PpsStorage[stepSize][i] = this.PpsStorage[prevStep1][i] + this.PpsStorage[prevStep2][i];
//                    }
//                }
//            }
//        });
//    }
//
//  addUp(start, end) {
//    let totalSum = 0;
//    let remainingDays = end - start + 1;
//    const path = {};
//
//    while (remainingDays > 0) {
//      let selectedStepSize = null;
//      for (let i = this.stepSizes.length - 1; i >= 0; i--) {
//        const stepSize = this.stepSizes[i];
//        if (remainingDays >= stepSize) {
//          selectedStepSize = stepSize;
//          break;
//        }
//      }
//
//      if (selectedStepSize !== null) {
//        const index = Math.floor((start - 1) / selectedStepSize);
//        totalSum += selectedStepSize; // Simplification for demonstration
//        start += selectedStepSize;
//        remainingDays -= selectedStepSize;
//
//        if (!path[selectedStepSize]) {
//          path[selectedStepSize] = [];
//        }
//        path[selectedStepSize].push(index);
//      }
//    }
//
////    // Print the path
////    Object.keys(path).forEach((stepSize) => {
////      console.log(`PpsStorageStepSize${stepSize}: [${path[stepSize].join(', ')}]`);
////    });
//
//    // Return both the total sum and the path
//    return { totalSum, path };
//  }
//}

// TODO -- fillArrays() is not efficient
// TODO -- addUp does not work. The original function, now removed, was too simple
/// Consider reviewing the existing _totalPps function in Calendar.sol in the unit-test branch and expanding it to fib numbers
/// TODO -- Update the solidity code _summarizePeriodThrough and _totalPpsFib with solidity code that matches the below functions

class FibonacciStorage {
    constructor(initialArray = null) {
        this.stepSizes = [1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584, 4181];
        this.PpsStorage = {};

        // Initialize PpsStorage with the initial array for step size 1, if provided
        if (initialArray) {
            // Check that each element in the initial array has 'advanced' and 'basic' properties
            if (initialArray.every(item => item.hasOwnProperty('advanced') && item.hasOwnProperty('basic'))) {
                this.PpsStorage[1] = initialArray;
            } else {
                throw new Error('Each element in the initial array must have both "advanced" and "basic" properties.');
            }
        } else {
            this.PpsStorage[1] = new Array(10000).fill({ advanced: 1, basic: 1 });
        }

        this.fillArrays();

        console.log("this is PpsStorage[2]")
        for (let i = 0; i < 5; i++) {
            console.log(this.PpsStorage[2][i]);
        }
    }
    // This method works, but is much more brute force than we need.
fillArrays() {
    this.stepSizes.forEach((stepSize, index) => {
        if (stepSize !== 1) { // Skip the first step size since it's already initialized
            const maxIndex = Math.floor(10000 / stepSize);
            this.PpsStorage[stepSize] = new Array(maxIndex).fill({ advanced: 0, basic: 0 });
            for (let i = 0; i < maxIndex; i++) {
                let start = i * stepSize;
                let end = (i + 1) * stepSize - 1;

                // Initialize sums for the current range
                let advancedSum = 0;
                let basicSum = 0;

                // Sum the values from PpsStorage[1] for the current range
                for (let j = start; j <= end; j++) {
                    advancedSum += this.PpsStorage[1][j].advanced;
                    basicSum += this.PpsStorage[1][j].basic;
                }

                // Store the sums in PpsStorage for the current step size and range
                this.PpsStorage[stepSize][i] = { advanced: advancedSum, basic: basicSum };
            }
        }
    });
}



//
//    addUp(start, end, isBasicPolicy) {
//        let totalSum = 0;
//        let remainingDays = end - start + 1;
//        const path = {};
//
//        while (remainingDays > 0) {
//            let selectedStepSize = null;
//            for (let i = this.stepSizes.length - 1; i >= 0; i--) {
//                const stepSize = this.stepSizes[i];
//                if (remainingDays >= stepSize) {
//                    selectedStepSize = stepSize;
//                    break;
//                }
//            }
//
//            if (selectedStepSize !== null) {
//                const index = Math.floor((start - 1) / selectedStepSize);
//                const data = this.PpsStorage[selectedStepSize][index];
//                totalSum += (isBasicPolicy === 1) ? data.basic : data.advanced;
//                start += selectedStepSize;
//                remainingDays -= selectedStepSize;
//
//                // Add the index to the path for the selected step size
//                if (!path[selectedStepSize]) {
//                    path[selectedStepSize] = [];
//                }
//                path[selectedStepSize].push(index);
//            }
//        }
//
//        // Return both the total sum and the path
//        return { totalSum, path };
//    }

    addUp(start, end, isBasicPolicy) {
        let totalSum = 0;
        let currentIndex = start - 1; // Adjust for zero-based indexing

        while (currentIndex < end) {
            // Find the largest Fibonacci step size that fits into the remaining range
            let selectedStepSize = this.stepSizes.find(stepSize => (currentIndex + stepSize) <= end);

            if (selectedStepSize) {
                // Calculate the index in PpsStorage for the selected step size
                let index = Math.floor(currentIndex / selectedStepSize);

                // Handle the middle subrange if the start is not aligned with the segment
                if (currentIndex % selectedStepSize !== 0) {
                    // Calculate the sum for the partial segment
                    let partialSum = 0;
                    for (let i = currentIndex; i < (index + 1) * selectedStepSize && i < end; i++) {
                        partialSum += (isBasicPolicy === 1) ? this.PpsStorage[1][i].basic : this.PpsStorage[1][i].advanced;
                    }
                    totalSum += partialSum;
                    currentIndex = (index + 1) * selectedStepSize;
                }

                // Handle full segments
                while (currentIndex + selectedStepSize <= end) {
                    // Retrieve the sum for the selected step size and index
                    const data = this.PpsStorage[selectedStepSize][index];
                    totalSum += (isBasicPolicy === 1) ? data.basic : data.advanced;
                    currentIndex += selectedStepSize;
                    index++;
                }
            } else {
                // If no step size fits, use individual values from PpsStorage[1]
                const data = this.PpsStorage[1][currentIndex];
                totalSum += (isBasicPolicy === 1) ? data.basic : data.advanced;
                currentIndex++;
            }
        }

        return totalSum;
    }
}




module.exports = {
  format,
  parse,
  randomAddress,
  genMTree,
  beginCollateral,
  FibonacciStorage
};

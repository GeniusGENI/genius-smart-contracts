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
    }


    fillArrays() {
        this.stepSizes.forEach((stepSize, index) => {
            if (stepSize !== 1) { // Skip the first step size since it's already initialized
                const maxIndex = Math.floor(10000 / stepSize);
                this.PpsStorage[stepSize] = new Array(maxIndex + 1).fill({ advanced: 0, basic: 0 });
                for (let i = 0; i <= maxIndex; i++) {
                    if (stepSize === 2) {
                        this.PpsStorage[stepSize][i] = {
                            advanced: 2 * this.PpsStorage[1][i].advanced,
                            basic: 2 * this.PpsStorage[1][i].basic
                        };
                    } else {
                        const prevStep1 = this.stepSizes[index - 1];
                        const prevStep2 = this.stepSizes[index - 2];
                        this.PpsStorage[stepSize][i] = {
                            advanced: this.PpsStorage[prevStep1][i].advanced + this.PpsStorage[prevStep2][i].advanced,
                            basic: this.PpsStorage[prevStep1][i].basic + this.PpsStorage[prevStep2][i].basic
                        };
                    }
                }
            }
        });
    }

    addUp(start, end, isBasicPolicy) {
        let totalSum = 0;
        let remainingDays = end - start + 1;
        const path = {};

        while (remainingDays > 0) {
            let selectedStepSize = null;
            for (let i = this.stepSizes.length - 1; i >= 0; i--) {
                const stepSize = this.stepSizes[i];
                if (remainingDays >= stepSize) {
                    selectedStepSize = stepSize;
                    break;
                }
            }

            if (selectedStepSize !== null) {
                const index = Math.floor((start - 1) / selectedStepSize);
                const data = this.PpsStorage[selectedStepSize][index];
                totalSum += (isBasicPolicy === 1) ? data.basic : data.advanced;
                start += selectedStepSize;
                remainingDays -= selectedStepSize;

                // Add the index to the path for the selected step size
                if (!path[selectedStepSize]) {
                    path[selectedStepSize] = [];
                }
                path[selectedStepSize].push(index);
            }
        }

        // Return both the total sum and the path
        return { totalSum, path };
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

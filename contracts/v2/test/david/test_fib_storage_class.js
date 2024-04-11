// to run:
// npx mocha contracts/v2/test/david/test_fib_storage_class.js


const { expect } = require('chai');
const {FibonacciStorage} = require('../../utils/index'); // Adjust the path as needed
const {extractTestCases} = require('./extractTestCases');

const INCLUDE_EXCEL_TESTS = false;
const excelTestCases = INCLUDE_EXCEL_TESTS ? extractTestCases() :  [];



const testCases = [
  {
    start: 1,
    end: 2,
    expectedSum: 2,
    expectedPath: {
      2: [0],
    }
  },
  {
    start: 1,
    end: 7,
    expectedSum: 7,
    expectedPath: {
      5: [0],
      2: [2]
    }
  },
  {
    start: 7,
    end: 10,
    expectedSum: 4,
    expectedPath: {
      3: [2],
      1: [9]
    }
  },
  {
    start: 9,
    end: 16,
    expectedSum: 8,
    expectedPath: {
      8: [1]
    }
  },
  {
    start: 7,
    end: 20,
    expectedSum: 14,
    expectedPath: {
      13: [0],
      1: [19]
    }
  },
  {
    start: 1,
    end: 4444,
    expectedSum: 4444,
    expectedPath: {
      4181: [0],
      233: [17],
      21: [210],
      8: [554],
      1: [4443]
    }
  },
  {
    start: 1,
    end: 2439,
    expectedSum: 2439,
    expectedPath: {
      1597: [0],
      610: [2],
      144: [15],
      55: [42],
      21: [114],
      8: [303],
      3: [811],
      1: [2438]
    }
  }
]



describe('FibonacciStorage all ones', function () {
  const fibonacciStorage = new FibonacciStorage();

  // hardcoded testCases which test the full path
  testCases.forEach(({ start, end, expectedSum, expectedPath }) => {
    it(`should add up from ${start} to ${end} correctly`, function () {
      const { totalSum, path } = fibonacciStorage.addUp(start, end, true);
      console.log({totalSum});
      console.log({path});
      expect(totalSum).to.equal(expectedSum);
      expect(path).to.deep.equal(expectedPath);
    });
  });

  // test cases from Excel which only test number in each stored stepSize
  excelTestCases.forEach(({ start, end, expectedSum, expectedPathTotals }) => {
    it(`should add up from ${start} to ${end} correctly`, function () {
      const { totalSum, path } = fibonacciStorage.addUp(start, end, true);
      expect(totalSum).to.equal(expectedSum);

      const convertedPathTotals = Object.keys(path).reduce((acc, key) => {
        acc[key] = [path[key].length]; // Store the count of elements in each array
        return acc;
      }, {});
      expect(convertedPathTotals).to.deep.equal(expectedPathTotals);
//      expect(path).to.deep.equal(expectedPath);
    });
  });
});



describe('FibonacciStorage increasing value ones', function () {
    let array = new Array(10000);
    for (let i = 0; i <= 10000; i++) {
        array[i] = { advanced: i, basic: i };
    }

  const fibonacciStorage = new FibonacciStorage(array);

  // hardcoded testCases which test the full path
  testCases.forEach(({ start, end, expectedSum, expectedPath }) => {
    it(`should add up from ${start} to ${end} correctly`, function () {
      expectedSum = end*(end+1)/2 - (start-1)*(start)/2
      console.log({expectedSum});
      const { totalSum, path } = fibonacciStorage.addUp(start, end, true);
      console.log({totalSum});
      console.log({path});
      expect(totalSum).to.equal(expectedSum);
      expect(path).to.deep.equal(expectedPath);
    });
  });




});

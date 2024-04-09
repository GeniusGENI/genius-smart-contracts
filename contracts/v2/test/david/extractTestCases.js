const xlsx = require('xlsx');
const path = require('path');

const extractTestCases = () => {
  const workbook = xlsx.readFile(path.join(__dirname, 'data', 'FibStorage.xlsx'));
  const sheet = workbook.Sheets[workbook.SheetNames[0]];
  const data = xlsx.utils.sheet_to_json(sheet, { header: 1 }); // Read the sheet as an array of arrays

  // Extract column names for step sizes from the first row
  const columnNames = data[4];
  const stepSizeColumnIndices = {};



  for (let i = 21; i <= 38; i++) { // Columns V through AM
    const columnName = columnNames[i].toString();
    if (typeof columnName === 'string') {
      const stepSize = parseInt(columnName.replace('PpsStorageStepSize', ''), 10);
      stepSizeColumnIndices[stepSize] = i;
    }
  }


  // Loop through the data rows to collect the test cases
  const testCases = data.slice(5).map(row => { // Skip the initial rows
    const endDay = row[0];
    const path = {};

    Object.keys(stepSizeColumnIndices).forEach(stepSize => {
      const columnIndex = stepSizeColumnIndices[stepSize];
      const cellValue = row[columnIndex];
      if (cellValue !== undefined && cellValue > 0) {
        path[parseInt(stepSize, 10)] = [cellValue];
      }

//      console.log(columnIndex);
//      console.log(cellValue);
//      console.log(path);
//
//      console.log(stepSizeColumnIndices);
//      process.exit(0)


    });

      console.log(path);

    return {
      start: 1,
      end: endDay,
      expectedSum: endDay,
      expectedPathTotals: path
    };
  });

  return testCases;
};

module.exports = { extractTestCases };

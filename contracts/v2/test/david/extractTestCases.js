const xlsx = require('xlsx');
const path = require('path');

const extractTestCases = () => {
  const workbook = xlsx.readFile(path.join(__dirname, 'data', 'FibStorage.xlsx'));
  const sheet = workbook.Sheets[workbook.SheetNames[0]];
  const data = xlsx.utils.sheet_to_json(sheet);

  return data.map(row => {
    const endDay = row['Days Served'];
    const path = {};
    Object.keys(row).forEach(key => {
      if (key.startsWith('PpsStorageStepSize')) {
        const stepSize = parseInt(key.replace('PpsStorageStepSize', ''), 10);
        if (row[key]) {
          path[stepSize] = [row[key] - 1]; // Subtracting 1 to match the zero-based index
        }
      }
    });
    return {
      start: 1,
      end: endDay,
      expectedSum: endDay,
      expectedPath: path
    };
  });
};

module.exports = extractTestCases;

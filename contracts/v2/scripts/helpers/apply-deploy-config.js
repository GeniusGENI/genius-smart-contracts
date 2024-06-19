const fs = require('fs');
const path = require('path');
let config = require('../config/deploy-config');
const args = process.argv.slice(2);
const env = args[0];
config = config[env];

console.log('applying config for env:', env);

const filePathGeniusAll = path.join(__dirname, '../../contracts/AllContracts.sol');

let fileContentGeniusAll = fs.readFileSync(filePathGeniusAll, 'utf8');


for (const [key, value] of Object.entries(config)) {

  if (key === 'GENIUS_ENVIRONMENT') {
    fileContentGeniusAll = fileContentGeniusAll.replace(new RegExp(
        `uint256 constant GENIUS_ENVIRONMENT = .*?;`, 'g'),
      `uint256 constant GENIUS_ENVIRONMENT = ${value};`
    );
  } else {
    fileContentGeniusAll = fileContentGeniusAll.replace(
      new RegExp(`address constant ${key} = .*?;`, 'g'),
      `address constant ${key} = ${value};`
    );
  }

}

fs.writeFileSync(filePathGeniusAll, fileContentGeniusAll);

console.log('config applied');

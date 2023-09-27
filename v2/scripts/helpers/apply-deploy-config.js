const fs = require('fs');
const path = require('path');
let config = require('../config/deploy-config');
const args = process.argv.slice(2);
const env = args[0];
config = config[env];

console.log('applying config for env:', env);

const filePathGeniusCore = path.join(__dirname, '../../contracts/GeniusCore.sol');
const filePathGeniusLib = path.join(__dirname, '../../contracts/GeniusLib.sol');

let fileContentGeniusCore = fs.readFileSync(filePathGeniusCore, 'utf8');
let fileContentGeniusLib = fs.readFileSync(filePathGeniusLib, 'utf8');

for (const [key, value] of Object.entries(config.core)) {

  if (key === 'GENIUS_ENVIRONMENT') {
    fileContentGeniusCore = fileContentGeniusCore.replace(new RegExp(
        `uint256 constant GENIUS_ENVIRONMENT = .*?;`, 'g'),
      `uint256 constant GENIUS_ENVIRONMENT = ${value};`
    );
  } else {
    fileContentGeniusCore = fileContentGeniusCore.replace(
      new RegExp(`address constant ${key} = .*?;`, 'g'),
      `address constant ${key} = ${value};`
    );
  }

}

for (const [key, value] of Object.entries(config.lib)) {

  fileContentGeniusLib = fileContentGeniusLib.replace(new RegExp(
    `address constant ${key} = .*?;`, 'g'),
    `address constant ${key} = ${value};`
  );

}

fs.writeFileSync(filePathGeniusCore, fileContentGeniusCore);
fs.writeFileSync(filePathGeniusLib, fileContentGeniusLib);

console.log('config applied');

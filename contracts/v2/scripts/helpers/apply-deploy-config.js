const fs = require('fs');
const path = require('path');
const dotenv = require('dotenv');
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

const envPath = path.resolve('.env');
const envConfig = dotenv.parse(fs.readFileSync(envPath));

const projectDir = envConfig['PROJECT_DIR'] || '~/dev/genius-v2';
const web3Dir = envConfig['WEB3_DIR'] || '~/dev/gsfc-web3';

const scriptPath = path.resolve('start.sh');

let scriptContent = fs.readFileSync(scriptPath, 'utf8');

scriptContent = scriptContent
  .replace(/^PROJECT_DIR=.*/m, `PROJECT_DIR=${projectDir}`)
  .replace(/^WEB3_DIR=.*/m, `WEB3_DIR=${web3Dir}`);

fs.writeFileSync(scriptPath, scriptContent, 'utf8');

console.log('config applied');

 const {deployAllContracts} = require('../utils/deployment');

const main = async () => {
 await deployAllContracts({verbose: true});
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });

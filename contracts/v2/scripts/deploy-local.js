import {deployAllContracts} from '../utils/deployment';

const main = async () => {
 await deployAllContracts();
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });

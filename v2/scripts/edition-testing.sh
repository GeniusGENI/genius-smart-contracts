# Note: this script requires that you...
# 1. run it from the GSFC repository root directory.
# 2. the parent directory contains the genft-editions directory (repository).

if [ -f "./data/addresses.json" ]; then
    rm ./data/addresses.json
fi

if ps aux | grep -v grep | grep "hardhat node" > /dev/null
then
    pkill -f "hardhat node"
    sleep 2
fi

npx hardhat node &
sleep 5 &&
npm run deploy-localhost-edition-testing &&
cd ../genft-editions &&
npm run deploy-localhost-edition-testing

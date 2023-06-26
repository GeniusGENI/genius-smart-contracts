if ps aux | grep -v grep | grep "hardhat node" > /dev/null
then
    pkill -f "hardhat node"
    sleep 2
fi

npx hardhat node &
sleep 5 &&
cd ~/dev/gsfc &&
npm run deploy-localhost-edition-testing &&
cd ~/dev/genft-editions &&
npm run deploy-localhost-edition-testing


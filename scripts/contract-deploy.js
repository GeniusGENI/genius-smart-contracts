const hre = require("hardhat");

const deployEdition = async (gnftPrivKey, Gnft, Genius, StabilityPool, baseURI) => {
    let Edition;
    if(gnftPrivKey == null) {
        Edition = await hre.ethers.getContractFactory("Edition001");
    } else {
        Edition = await hre.ethers.getContractFactory("Edition001", {
            signer: gnftPrivKey,
          });
    } 
    Edition = await Edition.deploy(Genius.address, Gnft.address, 
    StabilityPool.address, baseURI);
    await Edition.deployed();
    await Gnft.newEdition(Edition.address);
    return Edition;
}

module.exports = {
    deployEdition,
}

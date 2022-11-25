const _getBinValue = (binData, start, end) => {
    let data = binData;
    while(data.length < 256) {
        data = "0" + data;
    }
    return "0b" + data.substring(data.length-end-1, data.length-start);
}

/*
    uint72          miner.principal            -->  data0 [ 71 :   0 ]
    uint16          miner.promiseDays          -->  data0 [ 87 :  72 ]
    uint64          miner.rewardShares         -->  data0 [ 151:  88 ]
    uint32          miner.startDay             -->  data0 [ 183: 152 ]
    uint32          miner.lemClaimDay          -->  data0 [ 215: 184 ]
    uint256         miner.penaltyDelta         -->  data1 [ 255:   0 ]
    uint64          miner.debtIssueRate        -->  data2 [  63:   0 ]
    bool            miner.policy               -->  data2 [  71:  64 ]
    bool            miner.auctioned            -->  data2 [  79:  72 ]
    bool            miner.exodus               -->  data2 [  87:  80 ]
    uint32          miner.ended                -->  data2 [ 119:  88 ]
    bool            miner.nonTransferable      -->  data2 [ 127: 120 ]
*/
const unpackNewGeniusMiner = (data0, data1, data2) => {
    const binData0 = BigInt(data0).toString(2);
    const binData1 = BigInt(data1).toString(2);
    const binData2 = BigInt(data2).toString(2);

    let miner = {};
    
    miner.principal = BigInt(_getBinValue(binData0, 0, 71)).toString(10);
    miner.promiseDays = BigInt(_getBinValue(binData0, 72, 87)).toString(10);
    miner.rewardShares = BigInt(_getBinValue(binData0, 88, 151)).toString(10);
    miner.startDay = BigInt(_getBinValue(binData0, 152, 183)).toString(10);
    miner.lemClaimDay = BigInt(_getBinValue(binData0, 184, 215)).toString(10);
    
    miner.penaltyDelta = BigInt(_getBinValue(binData1, 0, 255)).toString(10);
    
    miner.debtIssueRate = BigInt(_getBinValue(binData2, 0, 63)).toString(10);
    miner.policy = BigInt(_getBinValue(binData2, 64, 71)).toString(10);
    miner.auctioned = BigInt(_getBinValue(binData2, 72, 79)).toString(10);
    miner.exodus = BigInt(_getBinValue(binData2, 80, 87)).toString(10);
    miner.ended = BigInt(_getBinValue(binData2, 88, 119)).toString(10);
    miner.nonTransferable = BigInt(_getBinValue(binData2, 120, 127)).toString(10);
    
    let ret = [
        {   
            name: "miner",
            type: "Miner",
            value: miner
        }
    ];
    return ret;
}

module.exports = {
    unpackNewGeniusMiner,
}

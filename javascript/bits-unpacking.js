const _getBinValue = (binData, start, end) => {
    let data = binData;
    while(data.length < 256) {
        data = "0" + data;
    }
    return "0b" + data.substring(data.length-end-1, data.length-start);
}

/*  ClaimPacked

    uint160           destination       -->  data0 [ 159:  0]
    uint72            amount            -->  data0 [ 231:160]
*/
/**
 * @dev Unpacking parameters of event ClaimPacked(uint256 data0)
 * @param data0 bit-packed data
 * @return parameter values of Claim
 */
const unpackClaim = (data0) => {
    const binData = BigInt(data0).toString(2);
    const destination = "0x" + BigInt(_getBinValue(binData, 0, 159)).toString(16);
    const amount = BigInt(_getBinValue(binData, 160, 231)).toString(10);
    let ret = [
        {   
            name: "destination",
            type: "address",
            value: destination
        },
        {
            name: "amount",
            type: "uint256",
            value: amount
        }
    ];
    return ret;
}

//let data = "0x123ffffffffffffffffffffffffffffffffffffffff";
//let ret = unpackClaim(data);
//console.log(ret);

/*  ClaimPost720Packed

    uint160           benefactor       -->  data0 [ 159:  0]
    uint160           claimant         -->  data1 [ 159:  0]
    uint72            amount           -->  data1 [ 231:160]
*/ 
/**
 * @dev Unpacking parameters of event ClaimPost720Packed(uint256 data0, uint256 data1)
 * @param data0 the first bit-packed data
 * @param data1 the second bit-packed data
 * @return parameter values of ClaimPost720
 */
 const unpackClaimPost720 = (data0, data1) => {
    const binData0 = BigInt(data0).toString(2);
    const binData1 = BigInt(data1).toString(2);
    const benefactor = "0x" + BigInt(_getBinValue(binData0, 0, 159)).toString(16);
    const claimant = "0x" + BigInt(_getBinValue(binData1, 0, 159)).toString(16);
    const amount = BigInt(_getBinValue(binData1, 160, 231)).toString(10);
    let ret = [
        {   
            name: "benefactor",
            type: "address",
            value: benefactor
        },
        {   
            name: "claimant",
            type: "address",
            value: claimant
        },
        {
            name: "amount",
            type: "uint256",
            value: amount
        }
    ];
    return ret;
}

/*  NewGeniusMinerPacked

    uint160          owner                      -->  data0 [ 159:   0]
    bool             miner.policy               -->  data0 [ 167: 160]
    bool             miner.auctioned            -->  data0 [ 175: 168]
    bool             miner.exodus               -->  data0 [ 183: 176]
    bool             miner.ended                -->  data0 [ 191: 184]
    uint72           miner.principal            -->  data1 [ 71:    0]
    uint16           miner.promiseDays          -->  data1 [ 87:   72]
    uint64           miner.shareRate            -->  data1 [ 151:  88]
    uint64           miner.rewardShares         -->  data1 [ 215: 152]
    uint16           miner.startDay             -->  data1 [ 231: 216]
    uint16           miner.lemClaimDay          -->  data1 [ 247: 232]
    uint256          miner.penaltyDelta         -->  data2 [ 255:   0]
    
*/
/**
 * @dev Unpacking parameters of event NewGeniusMinerPacked(uint256 data0, uint256 data1, uint256 data2)
 * @param data0 the first bit-packed data
 * @param data1 the second bit-packed data
 * @param data1 the second bit-packed data
 * @return parameter values of NewGeniusMiner
 */

 const unpackNewGeniusMiner = (data0, data1, data2) => {
    const binData0 = BigInt(data0).toString(2);
    const binData1 = BigInt(data1).toString(2);
    const binData2 = BigInt(data2).toString(2);

    let miner = {};
    const owner = "0x" + BigInt(_getBinValue(binData0, 0, 159)).toString(16);

    miner.policy = BigInt(_getBinValue(binData0, 160, 167)).toString(10);
    miner.auctioned = BigInt(_getBinValue(binData0, 168, 175)).toString(10);
    miner.exodus = BigInt(_getBinValue(binData0, 176, 183)).toString(10);
    miner.ended = BigInt(_getBinValue(binData0, 184, 191)).toString(10);
    miner.principal = BigInt(_getBinValue(binData1, 0, 71)).toString(10);
    miner.promiseDays = BigInt(_getBinValue(binData1, 72, 87)).toString(10);
    miner.shareRate = BigInt(_getBinValue(binData1, 88, 151)).toString(10);
    miner.rewardShares = BigInt(_getBinValue(binData1, 152, 215)).toString(10);
    miner.startDay = BigInt(_getBinValue(binData1, 216, 231)).toString(10);
    miner.lemClaimDay = BigInt(_getBinValue(binData1, 232, 247)).toString(10);
    miner.penaltyDelta = BigInt(_getBinValue(binData2, 0, 255)).toString(10);
    
    let ret = [
        {   
            name: "owner",
            type: "address",
            value: owner
        },
        {   
            name: "miner",
            type: "Miner",
            value: miner
        }
    ];
    return ret;
}

module.exports = {
    unpackClaim,
    unpackClaimPost720,
    unpackNewGeniusMiner,
}

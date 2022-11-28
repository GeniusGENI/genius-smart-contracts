const _getBinValue = (binData, start, end) => {
    let data = binData;
    while(data.length < 256) {
        data = "0" + data;
    }
    return "0b" + data.substring(data.length-end-1, data.length-start);
}
//************************************************************/
/*  Bid
    uint24              totalBids          -->  data0 [ 23:   0]
    address             bidder             -->  data0 [ 183 : 24]
    uint72              amount             -->  data0 [ 255: 184]
    uint256   indexed   minerIndex
    address   indexed   owner
*/

/**
 * @dev event Bid(
        uint256 data0,
        address indexed bidder,
        address indexed owner
    );
 * @param data0 bit-packed data
 * @return parameter values of Claim
 */
 const unpackClaim = (data0) => {
    const binData = BigInt(data0).toString(2);
    const totalBids = BigInt(_getBinValue(binData, 0, 23)).toString(10);
    const bidder = "0x" + BigInt(_getBinValue(binData, 24, 183)).toString(16);
    const amount = BigInt(_getBinValue(binData, 184, 255)).toString(10);
    let ret = [
        {   
            name: "totalBids",
            type: "uint256",
            value: totalBids
        },
        {
            name: "bidder",
            type: "address",
            value: bidder
        },
        {
            name: "amount",
            type: "uint256",
            value: amount
        },
    ];
    return ret;
}

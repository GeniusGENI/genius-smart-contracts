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
    uint72              minerIndex         -->  data0 [ 95: 24]
    uint72              amount             -->  data0 [ 167: 96]
    address   indexed   bidder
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
 const unpackClaim = (data0, bidder, owner) => {
    const binData = BigInt(data0).toString(2);
    //const destination = "0x" + BigInt(_getBinValue(binData, 0, 159)).toString(16);
    const totalBids = BigInt(_getBinValue(binData, 0, 23)).toString(10);
    const minerIndex = BigInt(_getBinValue(binData, 24, 95)).toString(10);
    const amount = BigInt(_getBinValue(binData, 96, 167)).toString(10);
    let ret = [
        {   
            name: "totalBids",
            type: "uint256",
            value: totalBids
        },
        {
            name: "minerIndex",
            type: "uint256",
            value: minerIndex
        },
        {
            name: "amount",
            type: "uint256",
            value: amount
        },
        {
            name: "bidder",
            type: "address",
            value: bidder
        },
        {
            name: "owner",
            type: "address",
            value: owner
        }
    ];
    return ret;
}

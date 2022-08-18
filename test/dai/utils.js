// Convert a hex string to a byte array
function hexToBytes(hex) {
    if(hex.includes("0x"))
        hex = hex.substring(2, hex.length);
    for (var bytes = [], c = 0; c < hex.length; c += 2)
        bytes.push(parseInt(hex.substr(c, 2), 16));
    return bytes;
}

// Convert a byte array to a hex string
function bytesToHex(bytes) {
    for (var hex = [], i = 0; i < bytes.length; i++) {
        var current = bytes[i] < 0 ? bytes[i] + 256 : bytes[i];
        hex.push((current >>> 4).toString(16));
        hex.push((current & 0xF).toString(16));
    }
    return hex.join("");
}
const minerPopulations = [
    0,
    5,
    5,
    6,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    5,
    10,
    4000,
    1900,
    1133,
    43,
    8,
    4,
    2,
    5
];
module.exports = {
    hexToBytes,
    bytesToHex,
    minerPopulations,
}
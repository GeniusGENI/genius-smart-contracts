const { BigNumber} = require("ethers");

const tenExponent = (digits) => {
	return BigNumber.from(10).pow(digits);
};

const posE = (number, digits = 9, decimals = -1) => {
	number = number || "0";
	const bn = BigNumber.from(number);
	const exp = tenExponent(digits);
	const outcome = bn.mul(exp);
	if (decimals !== -1) {
		// @ts-ignore
		return outcome.toFixed(decimals);
	}
	return outcome.toString();
};

const negE = (number, digits = 9, decimals = -1) => {
	number = number || "0";
	const bn = BigNumber.from(number);
	const exp = tenExponent(digits);
	const outcome = bn.div(exp);
	if (decimals !== -1) {
		return outcome.toTwos(decimals);
	}
	return outcome.toString();
};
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

const addDays = async (days) => {
	await ethers.provider.send("evm_increaseTime", [days * 24 * 60 * 60]);
	await ethers.provider.send("evm_mine", []);
};
const timestampToDays = (ts) => {
	const bn = BigNumber.from(ts);
	const res = bn.div(24 * 60 * 60);
	return res.toNumber();
};
const daysToTimestamp = (days) => {
	const bn = BigNumber.from(days);
	const res = bn.mul(24 * 60 * 60);
	return res.toNumber();
};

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
const samplePercentile = [
0,
0,
0.0006982265047,
0.001396453009,
0.002234324815,
0.00293255132,
0.003630777824,
0.004329004329,
0.005027230834,
0.005725457338,
0.006423683843,
0.007121910348,
0.007820136852,
0.009216589862,
0.5677977936,
0.8331238654,
0.9913419913,
0.9973467393,
0.9984639017,
0.9990224829,
0.9993017735,
];
module.exports = {
    hexToBytes,
    bytesToHex,
    posE,
    negE,
    addDays,
    timestampToDays,
    daysToTimestamp,
    minerPopulations,
    samplePercentile
}

// Current trajectory:
//
// Use js file to gather data from hex staking
// Auto enter data on an excel/sheets file
// file  and data are read to determine if they have more or less than 4444 days on their stake and noted as either they are able to participate or not able to participate
// Secondary file of stakes that are able to participate are pulled and used on a solidity contract 



const Web3 = require('web3'); 
const client = require('node-rest-client-promise').Client();
const CONTRACT_ADDRESS = "0x2b591e99afE9f32eAA6214f7B7629768c40Eeb39";
const etherescan_url = `https://etherscan.io/address/0x2b591e99afe9f32eaa6214f7b7629768c40eeb39`

async function getContractAbi() {
    const etherescan_response = await client.getPromise(etherescan_url)
    const CONTRACT_ABI = JSON.parse(etherescan_response.data.result);
    return CONTRACT_ABI;
}

async function eventQuery(){
const CONTRACT_ABI = getContractAbi();
const contract = new web3.eth.Contract(CONTRACT_ABI, CONTRACT_ADDRESS);   
}

eventQuery();

// to find the stakeEnd for HEX
// TODO: Retrieve address and connect the startStake, startAmount and duration.
// TODO: Find stakes that are over 4444 days left?? Not sure how to create that parameter? stakeCount maybe?

contract.events.stakeEnd()
.on('data', (event) => {
	console.log(event);
})
.on('stakeEnd', console.stakeEnd);

contract.events.txnHash()
.on('data', (event) => {
	console.log(event);
})
.on('txnHash', console.txnHash);

contract.events.to()
.on('data', (event) => {
	console.log(event);
})
.on('to', console.to);

// Is there a way to find the path from start to end or end to start of the stake??
// stakeStart 
 
contract.events.stakeStart()
.on('data', (event) => {
	console.log(event);
})
.on('stakeStart', console.stakeStart);

// trying to collect the data ot export to an EXCEL file
// TODO Figure out how to get the data to the excel sheet so this actually works

const XLSX = require ('xlsx');
const path = require('path');

const workSheetColumnName = [
    "Stake End",
    "Txn Hash",
    "To",
];
const workSheetName = 'Staked Users over 4444 Days';
const filePath = "./stakedusersover4444days";

const exportstakedusersover4444daysToExcel = (workSheetColumnName, workSheetName, filePath) => {
    const data = (list of data that needs to be compiled) {
        return [stakeEnd, txnHash, to]
    }
}

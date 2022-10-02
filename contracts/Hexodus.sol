pragma solidity ^0.8.4;

import 'hardhat/console.sol';

interface IGenius {
    function balanceOf(address owner) external view returns (uint256);

    function transferFrom(
        address from,
        address to,
        uint256 amount
    ) external returns (bool);

    function oaGrantor() external returns (address);
}

interface IMiners {
    function mintHexodusMiner(
        address owner,
        uint256 principal,
        uint256 promiseDays
    ) external;
}

contract Hexodus {
    uint256 internal constant REGISTRATION_BASE_FEE = 5555444400000;
    uint256 public HexodusReserve = 1200000000000000000;
    uint256 internal constant PHI = 1618033988749894848204586834;
    uint256 internal constant PHI_PRECISION = 1000000000000000000000000000;
    int256 internal constant HEXODUS_REQUEST_STATUS_GRANTED = 1;
    int256 internal constant HEXODUS_REQUEST_STATUS_DENIED = 0;
    int256 internal constant HEXODUS_REQUEST_STATUS_NEW = - 1;

    struct HexodusRequest {
        uint256 id;
        uint256 promiseDays;
        uint256 requestDate;
        int256 status;
        uint256 stakeId;
        uint256 stakedHearts;
        uint256 payout;
        uint256 totalHexNuked;
    }

    mapping(address => HexodusRequest[]) public hexodusRequestStore;

    HexodusRequest[] internal _hexodusRequests;
    IGenius geniusContract;
    IMiners minersContract;
    address geniusContractAddress;
    address oaGrantor;

    constructor(address _geniusContract) {
        geniusContract = IGenius(_geniusContract);
        geniusContractAddress = _geniusContract;
        oaGrantor = geniusContract.oaGrantor();
    }

    function setMinersContract(address _mcAddress) external {
        require(msg.sender == geniusContractAddress, "u");
        minersContract = IMiners(_mcAddress);
    }

    function register(uint256 promiseDays, uint256 stakeId, uint256 stakedHearts, uint256 payout) external {

        uint256 currentBalance = geniusContract.balanceOf(msg.sender);
        require(currentBalance >= REGISTRATION_BASE_FEE, 'b');

        HexodusRequest memory request = HexodusRequest({
        id : _hexodusRequests.length,
        promiseDays : promiseDays,
        requestDate : block.timestamp,
        status : HEXODUS_REQUEST_STATUS_NEW,
        stakeId : stakeId,
        stakedHearts : stakedHearts,
        payout : payout,
        totalHexNuked : stakedHearts - payout
        });

        hexodusRequestStore[msg.sender].push(request);
        _hexodusRequests.push(request);

        geniusContract.transferFrom(msg.sender, address(this), REGISTRATION_BASE_FEE);
    }

    function deny(address requestor, uint256 requestIndex) external {
        require(msg.sender == oaGrantor, 'u');
        _hexodusRequests[requestIndex].status = hexodusRequestStore[requestor][requestIndex].status = HEXODUS_REQUEST_STATUS_DENIED;
    }

    function grant(address requestor, uint256 requestIndex) external {
        require(msg.sender == oaGrantor, 'u');
        require(HexodusReserve > 0, 'i');

        _hexodusRequests[requestIndex].status = hexodusRequestStore[requestor][requestIndex].status = HEXODUS_REQUEST_STATUS_GRANTED;

        uint256 principal = calculatePrincipalFromNukedHex(_hexodusRequests[requestIndex].totalHexNuked);
        uint256 promiseDays = _hexodusRequests[requestIndex].promiseDays;

        if (principal >= HexodusReserve) {
            minersContract.mintHexodusMiner(requestor, HexodusReserve, promiseDays);
            HexodusReserve = 0;
        } else {
            minersContract.mintHexodusMiner(requestor, principal, promiseDays);
            HexodusReserve -= principal;
        }

    }

    function calculatePrincipalFromNukedHex(uint256 hexNuked) public view returns (uint256) {
        return (hexNuked * PHI * 10) / PHI_PRECISION;
    }

    function getHexodusRequestsCount() external view returns (uint256) {
        return _hexodusRequests.length;
    }

    function getHexodusRequests(uint256 offset, uint256 numRecords)
    external
    view
    returns (HexodusRequest[] memory)
    {
        HexodusRequest[] memory requests = new HexodusRequest[](_hexodusRequests.length);
        uint256 counter;

        for (uint256 i = offset; i < offset + numRecords; i++) {
            requests[counter++] = _hexodusRequests[i];
        }
        return requests;
    }

}

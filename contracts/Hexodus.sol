pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

interface IGenius {
    function balanceOf(address owner) external view returns (uint256);

    function transferFrom(
        address from,
        address to,
        uint256 amount
    ) external returns (bool);

    function oaGrantor() external returns (address);
}

// TODO: make Non-reentrant
contract Hexodus {
    uint256 internal constant REGISTRATION_BASE_FEE = 5555444400000;
    uint256 public HexodusReserve = 1200000000000000000;
    uint256 internal constant PHI = 1618033988749894848204586834;
    uint256 internal constant PHI_PRECISION = 1000000000000000000000000000;
    int256 internal constant STATUS_MINTED = 2;
    int256 internal constant STATUS_GRANTED = 1;
    int256 internal constant STATUS_DENIED = 0;
    int256 internal constant STATUS_NEW = -1;

    struct HexodusRequest {
        uint256 id;
        uint256 requestDate;
        int256 status;
        uint256 stakeId;
        uint256 stakedHearts;
        uint256 payout;
        uint256 totalHexNuked;
    }

    event HexodusRequestGranted (address owner, uint256 principal);
    event HexodusRequestDenied (address owner);

    mapping(address => HexodusRequest[]) public hexodusRequestStore;

    HexodusRequest[] internal _hexodusRequests;
    IGenius geniusContract;
    address geniusContractAddress;
    address minersAddress;
    // TODO: remove this because the oaGrantor can change at any time.
    address oaGrantor;

    constructor(address _geniusContract, address _minersAddress) {
        geniusContract = IGenius(_geniusContract);
        geniusContractAddress = _geniusContract;
        minersAddress = _minersAddress;
        oaGrantor = geniusContract.oaGrantor();
    }

// TODO: make Non-reentrant
    function register(uint256 stakeId, uint256 stakedHearts, uint256 payout) external {

        uint256 currentBalance = geniusContract.balanceOf(msg.sender);
        require(currentBalance >= REGISTRATION_BASE_FEE, 'b');

        HexodusRequest memory request = HexodusRequest({
            id: _hexodusRequests.length,
            requestDate: block.timestamp,
            status: STATUS_NEW,
            stakeId: stakeId,
            stakedHearts: stakedHearts,
            payout: payout,
            totalHexNuked: stakedHearts - payout
        });

        hexodusRequestStore[msg.sender].push(request);
        _hexodusRequests.push(request);

        geniusContract.transferFrom(msg.sender, address(this), REGISTRATION_BASE_FEE);
    }

    function deny(address requestor, uint256 requestIndex) external {
        require(msg.sender == oaGrantor, 'u');
        _hexodusRequests[requestIndex].status = hexodusRequestStore[requestor][requestIndex].status = STATUS_DENIED;
        emit HexodusRequestDenied(requestor);
    }

    function grant(address requestor, uint256 requestIndex) external {
        require(msg.sender == oaGrantor, 'u');
        require(HexodusReserve > 0, '0');

        _hexodusRequests[requestIndex].status = hexodusRequestStore[requestor][requestIndex].status = STATUS_GRANTED;

        uint256 principal = calculatePrincipalFromNukedHex(_hexodusRequests[requestIndex].totalHexNuked);

        if (principal >= HexodusReserve) {
            HexodusReserve = 0;
            principal = HexodusReserve;
        } else {
            HexodusReserve -= principal;
        }

        ERC20(geniusContractAddress).transfer(requestor, principal);
        emit HexodusRequestGranted(requestor, principal);
    }

// TODO: probably better to do this calculation in Miners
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

    function setRequestMinted() external {
        require(msg.sender == minersAddress, 'u');
    }

// TODO: make Non-reentrant
    function decHexodusReserve(uint256 amount) external {
        require(msg.sender == minersAddress, 'u');
    }
}

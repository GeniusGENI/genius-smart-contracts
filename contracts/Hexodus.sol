pragma solidity ^0.8.4;
// NOTE: TODO: do we even need ERC20.sol anymore???
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

interface ICalendar {
    function increaseBurnedSupply(uint256 _amount) external;
}

interface IGenius {
    function balanceOf(address owner) external view returns (uint256);
    function burn(address owner, uint256 amount) external;
    function oaGrantor() external returns (address);
}

contract Hexodus is ReentrancyGuard {
    uint256 internal constant REGISTRATION_BASE_FEE = 5555444400000;
    // HexodusReserve is 1.2 Billioni GENI (1.2 Billion * 10^9 units / Genitos)
    // this is AT MOST 0.5% of the Genius total supply.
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

    event HexodusRequestRegistered (address requestor, uint256 stakeId,
        uint256 stakedHearts, uint256 payout)
    event HexodusRequestGranted (address requestor, uint256 requestIndex);
    event HexodusRequestDenied (address requestor, uint256 requestIndex);
    event HexodusRequestMinted (address requestor, uint256 requestIndex,
        uint256 amount);

    mapping(address => HexodusRequest[]) public hexodusRequestStore;

    HexodusRequest[] internal _hexodusRequests;
    ICalendar calendarContract;
    IGenius geniusContract;
    address minersAddress;

    constructor(address _geniusAddress, address _minersAddress,
        address _calendarAddress)
    {
        geniusContract = IGenius(_geniusAddress);
        minersAddress = _minersAddress;
        calendarContract = ICalendar(_calendarAddress);
    }

    // NOTE:
    // TODO: Johnathan: how can we have the Grantor front-end validate the
    // payout automatically for the OA Grantor?
    function register(uint256 stakeId, uint256 stakedHearts, uint256 payout)
        external nonReentrant
    {
        require(HexodusReserve > 0, '0');
        require(geniusContract.balanceOf(msg.sender) >= REGISTRATION_BASE_FEE,
            'b');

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

        geniusContract.burn(msg.sender, REGISTRATION_BASE_FEE);
        calendarContract.increaseBurnedSupply(REGISTRATION_BASE_FEE);
        emit HexodusRequestRegistered(msg.sender, stakeId, stakedHearts, payout);
    }

    function deny(address requestor, uint256 requestIndex) external {
        require(msg.sender == geniusContract.oaGrantor(), 'u');
        _hexodusRequests[requestIndex].status = hexodusRequestStore[requestor][requestIndex].status = STATUS_DENIED;
        emit HexodusRequestDenied(requestor, requestIndex);
    }

    function grant(address requestor, uint256 requestIndex) external {
        require(msg.sender == geniusContract.oaGrantor(), 'u');
        require(HexodusReserve > 0, '0');

        _hexodusRequests[requestIndex].status = hexodusRequestStore[requestor][requestIndex].status = STATUS_GRANTED;
        emit HexodusRequestGranted(requestor, requestIndex);
//        uint256 principal = calculatePrincipalFromNukedHex(_hexodusRequests[requestIndex].totalHexNuked);
//
//        if (principal >= HexodusReserve) {
//            principal = HexodusReserve;
//        }
//        HexodusReserve -= principal;
//        geniusContract.transfer(requestor, principal);
    }

// TODO: probably better to do this calculation in Miners
    function calculatePrincipalFromNukedHex(uint256 hexNuked) public view returns (uint256) {
        return hexNuked * PHI * 10 / PHI_PRECISION;
    }

    function getHexodusRequestsCount() external view returns (uint256) {
        return _hexodusRequests.length;
    }

    function getHexodusRequest(address requestor, uint256 requestIndex)
        external view
        returns (HexodusRequest)
    {
        // TODO: Dai, is this the proper way to create this function, grab
        // the mapping value, and return it?
        return hexodusRequestStore[requestor][requestIndex];
    }

    function getHexodusRequests(uint256 offset, uint256 numRecords)
    external
    view
    returns (HexodusRequest[] memory)
    {
        // TODO: wow, is it really wise to load the ENTIRE hexodusRequests into
        // memory?  or can we just read element-by-element from disk to populate
        // the requests[]?  Which will cost less on gas?
        HexodusRequest[] memory requests = new HexodusRequest[](_hexodusRequests.length);
        uint256 counter;

        for (uint256 i = offset; i < offset + numRecords; i++) {
            requests[counter++] = _hexodusRequests[i];
        }
        return requests;
    }

    function setRequestMinted(address requestor, uint256 requestIndex, uint256 amount) external {
        require(msg.sender == minersAddress, 'u');
        _hexodusRequests[requestIndex].status = hexodusRequestStore[requestor][requestIndex].status = STATUS_MINTED;
        emit HexodusRequestMinted(requestor, requestIndex, amount);
    }

    // TODO: should we make this nonReentrant?  or depend on the Miners
    // contract function that invokes this function? =X
    /**
     *
     */
    function decHexodusReserve(uint256 amount) external nonReentrant {
        require(msg.sender == minersAddress, 'u');
        if (amount >= HexodusReserve) {
            amount = HexodusReserve;
        }
        HexodusReserve -= amount;
    }
}

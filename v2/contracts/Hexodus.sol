// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

interface ICalendar {
    function increaseBurnedSupply(uint256 _amount) external;
}

interface IGenius {
    function balanceOf(address owner) external view returns (uint256);
    function burn(address owner, uint256 amount) external;
    function oaGrantor() external returns (address);
}

interface IMiners {
    function hexodusReserve() external view returns(uint256);
}

contract Hexodus is ReentrancyGuard {

    error ErrorNullAddress();
    error ErrorInvalid();
    error ErrorHexodusRequestNotFound();
    error ErrorUnauthorized();
    error ErrorHexodusExpired();

    uint256 internal constant REGISTRATION_BASE_FEE = 5555444400000;
    int16 internal constant STATUS_MINTED = 2;
    int16 internal constant STATUS_GRANTED = 1;
    int16 internal constant STATUS_DENIED = 0;
    int16 internal constant STATUS_NEW = -1;

    struct HexodusRequestStore {
        int16 status;
        uint40 requestDate;
        uint40 requestId;
        address requestor;
        uint40 stakeId;
        uint72 stakedHearts;
        uint72 payout;
        uint72 totalHexNuked;
        bytes32 txId;
    }

    // struct HexodusRequestCache {
    //     int256 status;
    //     uint256 requestDate;
    //     uint256 requestId;
    //     address requestor;
    //     uint256 stakeId;
    //     uint256 stakedHearts;
    //     uint256 payout;
    //     uint256 totalHexNuked;
    //     bytes32 txId;
    // }

    event HexodusRequestRegistered (address indexed requestor, uint256 stakeId,
        uint256 stakedHearts, uint256 payout);
    event HexodusRequestGranted (address indexed requestor,
        uint256 requestIndex);
    event HexodusRequestDenied (address indexed requestor,
        uint256 requestIndex);
    event HexodusRequestMinted (address indexed requestor, uint256 requestIndex,
        uint256 amount);

    // @dev hexodus requests
    HexodusRequestStore[] internal _hexodusRequests;
    // @dev variable to check if requestor has the hexodus request or not 
    mapping(address => mapping(uint256 => bool)) public hasHexodus;
    // @dev varaible to store requestor's hexodus request Ids in array
    mapping(address => uint256[]) public hexodusRequestIdStore;
    // @dev variable to check the owner of request
    mapping(uint256 => address) public requestOwner;

    ICalendar public calendarContract;
    IGenius public geniusContract;
    IMiners public minersContract;
    address public minersAddress;

    /** @param _geniusAddress genius contract address
     * @param _minersAddress miners contract address
     * @param _calendarAddress calendar contract address
     */
    constructor(address _geniusAddress, address _minersAddress,
        address _calendarAddress)
    {
        if (
            _geniusAddress == address(0) ||
            _minersAddress == address(0) ||
            _calendarAddress == address(0)
        ) {
            revert ErrorNullAddress();
        }

        geniusContract = IGenius(_geniusAddress);
        minersAddress = _minersAddress;
        minersContract = IMiners(_minersAddress);
        calendarContract = ICalendar(_calendarAddress);
    }

    /**
     * @dev modifier - requires that the msg.sender is the oaGrantor
     */
    modifier onlyOaGrantor() {
        if (msg.sender != geniusContract.oaGrantor()) {
            revert ErrorUnauthorized();
        }
        _;
    }

    /**
     * @dev modifier - requires that the requestor has an existing HexodusRequestStore
     * @param requestor - initiator of request
     * @param requestIndex - index of HexodusRequestStore
     */
    modifier checkHexodus(address requestor, uint256 requestIndex) {
        if (!hasHexodus[requestor][requestIndex]) {
            revert ErrorHexodusRequestNotFound();
        }
        _;
    }

    /**
     * @dev registers a HexodusRequestStore
     * @param stakeId - the Hex contract stake identifier
     * @param stakedHearts - amount of Hex staked
     * @param payout - endStake Hex payout
     * @param txId - transaction id
     */
    function register(uint256 stakeId, uint256 stakedHearts, uint256 payout,
        bytes32 txId) external nonReentrant
    {
        if (minersContract.hexodusReserve() == 0) {
            revert ErrorHexodusExpired();
        }
        if (msg.sender == geniusContract.oaGrantor()) {
            revert ErrorUnauthorized();
        }

        uint256 requestId = _hexodusRequests.length;

        HexodusRequestStore memory request = HexodusRequestStore({
            requestDate: uint40(block.timestamp),
            requestId: uint40(requestId),
            status: STATUS_NEW,
            stakeId: uint40(stakeId),
            stakedHearts: uint72(stakedHearts),
            payout: uint72(payout),
            totalHexNuked: uint72(stakedHearts - payout),
            requestor: msg.sender,
            txId: txId
        });

        _hexodusRequests.push(request);
        hasHexodus[msg.sender][requestId] = true;
        hexodusRequestIdStore[msg.sender].push(requestId);
        requestOwner[requestId] = msg.sender;

        geniusContract.burn(msg.sender, REGISTRATION_BASE_FEE);
        calendarContract.increaseBurnedSupply(REGISTRATION_BASE_FEE);
        emit HexodusRequestRegistered(msg.sender, stakeId, stakedHearts, payout);
    }

    /**
     * @dev Denies a HexodusRequestStore
     * @param requestor - initiator of request
     * @param requestIndex - index of HexodusRequestStore
     */
    function deny(address requestor, uint256 requestIndex)
        external onlyOaGrantor checkHexodus(requestor, requestIndex)
    {
        _hexodusRequests[requestIndex].status = STATUS_DENIED;
        emit HexodusRequestDenied(requestor, requestIndex);
    }

    /**
     * @dev Grants a HexodusRequestStore
     * @param requestor - initiator of request
     * @param requestIndex - index of HexodusRequestStore
     */
    function grant(address requestor, uint256 requestIndex)
        external onlyOaGrantor checkHexodus(requestor, requestIndex)
    {
        if (minersContract.hexodusReserve() == 0) {
            revert ErrorHexodusExpired();
        }
        _hexodusRequests[requestIndex].status = STATUS_GRANTED;
        emit HexodusRequestGranted(requestor, requestIndex);
    }

    /**
     * @dev Returns length of HexodusRequests Array
     */
    function length() external view returns (uint256) {
        return _hexodusRequests.length;
    }

    /**
     * @dev Checks if a HexodusRequestStore exists and returns a single request based on index
     * @param requestor - initiator of request
     * @param requestIndex - index of HexodusRequestStore
     */
    function getRequest(address requestor, uint256 requestIndex)
        external checkHexodus(requestor, requestIndex) view
        returns(HexodusRequestStore memory)
    {
        return _hexodusRequests[requestIndex];
    }

    /**
     * @dev Returns all HexodusRequests
     */
    function getRequests() external view returns(HexodusRequestStore[] memory) {
        return _hexodusRequests;
    }

    /**
     * @dev Returns all requests for a given requestor
     * @param requestor - initiator of request
     */
    function getOwnerRequests(address requestor)
        external view returns(HexodusRequestStore[] memory)
    {
        uint256[] memory ids = hexodusRequestIdStore[requestor];
        HexodusRequestStore[] memory requests = new HexodusRequestStore[](ids.length);
        for(uint256 i = 0; i < ids.length; i++) {
            requests[i] = _hexodusRequests[ids[i]];
        }
        return requests;
    }

    /**
     * @dev Returns a range of requests specified by offset and number of records
     * @param offset - starting index
     * @param numRecords - number of records to return
     */
    function getRequestsByOffset(uint256 offset, uint256 numRecords)
        external view returns (HexodusRequestStore[] memory)
    {
        if (numRecords == 0 || offset + numRecords > _hexodusRequests.length) {
            revert ErrorInvalid();
        }

        HexodusRequestStore[] memory requests = new HexodusRequestStore[](numRecords);
        uint256 counter;
        for (uint256 i = offset; i < offset + numRecords; i++) {
            requests[counter++] = _hexodusRequests[i];
        }
        return requests;
    }

    /**
     * @dev Emits the HexodusRequestMinted event upon successful minting from the Miners contract
     * @param requestor - initiator of request
     * @param requestIndex - index of HexodusRequestStore
     * @param amount - principal minted
     */
    function setRequestMinted(
        address requestor,
        uint256 requestIndex,
        uint256 amount
    ) external checkHexodus(requestor, requestIndex) {
        if (msg.sender != minersAddress) {
            revert ErrorUnauthorized();
        }

        _hexodusRequests[requestIndex].status = STATUS_MINTED;
        emit HexodusRequestMinted(requestor, requestIndex, amount);
    }

}

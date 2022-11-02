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
    uint256 internal constant REGISTRATION_BASE_FEE = 5555444400000;
    int256 internal constant STATUS_MINTED = 2;
    int256 internal constant STATUS_GRANTED = 1;
    int256 internal constant STATUS_DENIED = 0;
    int256 internal constant STATUS_NEW = -1;

    struct HexodusRequest {
        // NOTE add Id element if it need to be managed later
        uint256 requestDate;
        int256 status;
        uint256 stakeId;
        uint256 stakedHearts;
        uint256 payout;
        uint256 totalHexNuked;
    }

    event HexodusRequestRegistered (address requestor, uint256 stakeId,
        uint256 stakedHearts, uint256 payout);
    event HexodusRequestGranted (address requestor, uint256 requestIndex);
    event HexodusRequestDenied (address requestor, uint256 requestIndex);
    event HexodusRequestMinted (address requestor, uint256 requestIndex,
        uint256 amount);

    // @dev hexodus requests
    HexodusRequest[] internal _hexodusRequests;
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
        address _calendarAddress) {
        geniusContract = IGenius(_geniusAddress);
        minersAddress = _minersAddress;
        minersContract = IMiners(_minersAddress);
        calendarContract = ICalendar(_calendarAddress);
    }

    /**
     * @dev modifier - requires that the msg.sender is the oaGrantor
     * @param requestor initiator of request
     * @param requestIndex index of HexodusRequest
     */
    modifier onlyOaGrantor() {
        require(msg.sender == geniusContract.oaGrantor(), "u");
        _;
    }

    /**
     * @dev modifier - requires that the requestor has an existing HexodusRequest
     * @param requestor - initiator of request
     * @param requestIndex - index of HexodusRequest
     */
    modifier checkHexodus(address requestor, uint256 requestIndex) {
        require(hasHexodus[requestor][requestIndex], "X");
        _;
    }

    /**
     * @dev registers a HexodusRequest
     * @param stakeId - the Hex contract stake identifier
     * @param stakedHearts - amount of Hex staked
     * @param payout - endStake Hex payout
     */
    function register(uint256 stakeId, uint256 stakedHearts, uint256 payout)
        external nonReentrant {
        require(minersContract.hexodusReserve() > 0, "0");
        require(msg.sender != geniusContract.oaGrantor(), "u");

        HexodusRequest memory request = HexodusRequest({
            requestDate: block.timestamp,
            status: STATUS_NEW,
            stakeId: stakeId,
            stakedHearts: stakedHearts,
            payout: payout,
            totalHexNuked: stakedHearts - payout
        });

        _hexodusRequests.push(request);
        uint256 hId = _hexodusRequests.length - 1;
        hasHexodus[msg.sender][hId] = true;
        hexodusRequestIdStore[msg.sender].push(hId);
        requestOwner[hId] = msg.sender;

        geniusContract.burn(msg.sender, REGISTRATION_BASE_FEE);
        calendarContract.increaseBurnedSupply(REGISTRATION_BASE_FEE);
        emit HexodusRequestRegistered(msg.sender, stakeId, stakedHearts, payout);
    }

    /**
     * @dev Denies a HexodusRequest
     * @param requestor - initiator of request
     * @param requestIndex - index of HexodusRequest
     */
    function deny(address requestor, uint256 requestIndex) external
        onlyOaGrantor checkHexodus(requestor, requestIndex) {
        _hexodusRequests[requestIndex].status = STATUS_DENIED;
        emit HexodusRequestDenied(requestor, requestIndex);
    }

    /**
     * @dev Grants a HexodusRequest
     * @param requestor - initiator of request
     * @param requestIndex - index of HexodusRequest
     */
    function grant(address requestor, uint256 requestIndex) external
        onlyOaGrantor checkHexodus(requestor, requestIndex) {
        require(minersContract.hexodusReserve() > 0, "0");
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
     * @dev Checks if a HexodusRequest exists and returns a single request based on index
     * @param requestor - initiator of request
     * @param requestIndex - index of HexodusRequest
     */
    function getRequest(address requestor, uint256 requestIndex)
        external checkHexodus(requestor, requestIndex) view
        returns (HexodusRequest memory)
    {
        return _hexodusRequests[requestIndex];
    }

    /**
     * @dev Returns all HexodusRequests
     * @param requestor - initiator of request
     * @param requestIndex - index of HexodusRequest
     */
    function getRequests() external view returns(HexodusRequest[] memory) {
        return _hexodusRequests;
    }

    /**
     * @dev Returns all requests for a given requestor
     * @param requestor - initiator of request
     */
    function getOwnerRequests(address requestor) external view returns(HexodusRequest[] memory) {
        uint256[] memory ids = hexodusRequestIdStore[requestor];
        HexodusRequest[] memory requests = new HexodusRequest[](ids.length);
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
    function getRequestsByOffset(uint256 offset, uint256 numRecords) external view
        returns (HexodusRequest[] memory) {
        require(numRecords > 0, "invalid");
        HexodusRequest[] memory requests = new HexodusRequest[](numRecords);
        uint256 counter;

        for (uint256 i = offset; i < offset + numRecords; i++) {
            requests[counter++] = _hexodusRequests[i];
        }
        return requests;
    }

    /**
     * @dev Emits the HexodusRequestMinted event upon successful minting from the Miners contract
     * @param requestor - initiator of request
     * @param requestIndex - index of HexodusRequest
     * @param amount - principal minted
     */
    function setRequestMinted(address requestor, uint256 requestIndex, uint256 amount) external
        checkHexodus(requestor, requestIndex) {
        require(msg.sender == minersAddress, "u");
        _hexodusRequests[requestIndex].status = STATUS_MINTED;
        emit HexodusRequestMinted(requestor, requestIndex, amount);
    }

}

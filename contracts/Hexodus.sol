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

contract Hexodus is ReentrancyGuard {
    uint256 internal constant REGISTRATION_BASE_FEE = 5555444400000;
    // HexodusReserve is 1.2 Billioni GENI (1.2 Billion * 10^9 units / Genitos)
    // this is AT MOST 0.5% of the Genius total supply.
    uint256 public HexodusReserve = 1200000000000000000;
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
    address public minersAddress;

    /** @param _geniusAddress genius contract address
     * @param _minersAddress miners contract address
     * @param _calendarAddress calendar contract address
     */
    constructor(address _geniusAddress, address _minersAddress,
        address _calendarAddress) {
        geniusContract = IGenius(_geniusAddress);
        minersAddress = _minersAddress;
        calendarContract = ICalendar(_calendarAddress);
    }

    /** Define modifiers */
    modifier onlyOaGrantor() {
        require(msg.sender == geniusContract.oaGrantor(), "u");
        _;
    }

    /**
     * 
     */
    modifier checkHexodus(address requestor, uint256 requestIndex) {
        require(hasHexodus[requestor][requestIndex], "X");
        _;
    }

    /**
     * 
     */
    function register(uint256 stakeId, uint256 stakedHearts, uint256 payout)
        external nonReentrant {
        require(HexodusReserve > 0, "0");
        require(msg.sender != geniusContract.oaGrantor(), "u");
        require(geniusContract.balanceOf(msg.sender) >= REGISTRATION_BASE_FEE,
            "b");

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
     * 
     */
    function deny(address requestor, uint256 requestIndex) external
        onlyOaGrantor checkHexodus(requestor, requestIndex) {
        _hexodusRequests[requestIndex].status = STATUS_DENIED;
        emit HexodusRequestDenied(requestor, requestIndex);
    }

    /**
     * 
     */
    function grant(address requestor, uint256 requestIndex) external
        onlyOaGrantor checkHexodus(requestor, requestIndex) {
        require(HexodusReserve > 0, "0");
        _hexodusRequests[requestIndex].status = STATUS_GRANTED;
        emit HexodusRequestGranted(requestor, requestIndex);
    }

    /**
     * 
     */
    function length() external view returns (uint256) {
        return _hexodusRequests.length;
    }

    /**
     * 
     */
    function getRequest(address requestor, uint256 requestIndex)
        external checkHexodus(requestor, requestIndex) view
        returns (HexodusRequest memory)
    {
        return _hexodusRequests[requestIndex];
    }

    /**
     * 
     */
    function getRequests() external view returns(HexodusRequest[] memory) {
        return _hexodusRequests;
    }

    /**
     * 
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
     * 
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
     * 
     */
    function setRequestMinted(address requestor, uint256 requestIndex, uint256 amount) external
        checkHexodus(requestor, requestIndex) {
        require(msg.sender == minersAddress, "u");
        _hexodusRequests[requestIndex].status = STATUS_MINTED;
        emit HexodusRequestMinted(requestor, requestIndex, amount);
    }
    
    /**
     * 
     */
    function decHexodusReserve(uint256 amount) external {
        require(msg.sender == minersAddress, "u");
        HexodusReserve -= amount > HexodusReserve ? HexodusReserve : amount;
    }

}

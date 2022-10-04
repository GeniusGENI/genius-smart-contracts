// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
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
        uint256 stakedHearts, uint256 payout);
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

    function register(uint256 stakeId, uint256 stakedHearts, uint256 payout)
        external nonReentrant
    {
        require(HexodusReserve > 0, "0");
        require(msg.sender != geniusContract.oaGrantor(), "u");
        require(geniusContract.balanceOf(msg.sender) >= REGISTRATION_BASE_FEE,
            "b");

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
        require(msg.sender == geniusContract.oaGrantor(), "u");
        _hexodusRequests[requestIndex].status = hexodusRequestStore[requestor][requestIndex].status = STATUS_DENIED;
        emit HexodusRequestDenied(requestor, requestIndex);
    }

    function grant(address requestor, uint256 requestIndex) external {
        address oaGrantor = geniusContract.oaGrantor();
        require(msg.sender == oaGrantor && requestor != oaGrantor, "u");
        require(HexodusReserve > 0, "0");

        _hexodusRequests[requestIndex].status = hexodusRequestStore[requestor][requestIndex].status = STATUS_GRANTED;
        emit HexodusRequestGranted(requestor, requestIndex);
    }

    function getHexodusRequestsCount() external view returns (uint256) {
        return _hexodusRequests.length;
    }

    function getHexodusRequest(address requestor, uint256 requestIndex)
        external view
        returns (HexodusRequest memory)
    {
        return hexodusRequestStore[requestor][requestIndex];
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

    function setRequestMinted(address requestor, uint256 requestIndex, uint256 amount) external {
        require(msg.sender == minersAddress, "u");
        _hexodusRequests[requestIndex].status = hexodusRequestStore[requestor][requestIndex].status = STATUS_MINTED;
        emit HexodusRequestMinted(requestor, requestIndex, amount);
    }

    // TODO: should we make this nonReentrant?  or depend on the Miners
    // contract function that invokes this function? =X
    /**
     *
     */
    function decHexodusReserve(uint256 amount) external nonReentrant {
        require(msg.sender == minersAddress, "u");
        if (amount >= HexodusReserve) {
            amount = HexodusReserve;
        }
        HexodusReserve -= amount;
    }
}

// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";
import "../nft/EditionAbstract.sol";

error LiveEdition(uint256 passedTime);
error NoExistTokenIdInEdition();
error NotTokenOwnerForStake();
error HasNoStakedToken();
error NotOwnerOfStakedToken();
error ErrorNullAddress();

interface IGenius {
    //NOTE defines interfaces, here
}

interface IMiners {}

interface IAuction {}

interface ICalendar {}

interface IStability {}

interface IPenalty {
    function minerWeight(uint256 weight) external view returns (uint256);
}

contract StakingPoolMock is IERC1155Receiver, ReentrancyGuard, Ownable {
    // Penalty Counter Precision: 10 ** 12
    uint256 internal constant PENALTY_COUNTER_PRECISION = 1000000000000;
    uint256 constant PHI_PRECISION = 10**27;
    uint256 constant MAX_UINT =
        0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;
    uint256 constant MAX_MINT_X = 10**9;
    uint256 constant MAX_MINT_Y = 10**9;
    struct Edition {
        address editionAddress;
        uint256 startTime;
    }

    // Staker info
    struct Staker {
        // Amount of ERC721 Tokens staked
        uint256 amountStaked;
        // Last time of details update for this User
        uint256 timeOfLastUpdate;
    }

    // Mapping of User Address to Staker info in the edition given by Id
    mapping(uint256 => mapping(address => Staker)) public stakers;
    // Mapping of Token Id to staker. Made for the smart contract to remeber
    // who to send back the ERC721 Token to in the edition given by Id.
    mapping(uint256 => mapping(uint256 => address)) public stakerAddress;
    mapping(uint256 => address[]) public stakersArray;

    Edition[] public editionList;

    mapping(uint256 => Edition) public tokenEditionInfo;

    address public geniAddress;
    IGenius  _geniContract;
    address public minersAddress;
    IMiners _minersContract;
    address public stabilityAddress;
    IStability _stabilityContract;
    address public auctionAddress;
    IAuction _auctionContract;
    address public calendarAddress;
    ICalendar _calendarContract;
    
    address public penaltyAddress;
    IPenalty _penaltyContract;

    Edition public currentEdition;

    EditionAbstract public currentEditionContract;

    constructor(
        address _geniAddress,
        address _auctionAddress,
        address _calendarAddress,
        address _minersAddress,
        address _stabilityAddress,
        address _penaltyAddress
    ) {

        if (
            _geniAddress == address(0) ||
            _auctionAddress == address(0) ||
            _calendarAddress == address(0) ||
            _minersAddress == address(0) ||
            _stabilityAddress == address(0) ||
            _penaltyAddress == address(0)
        ) {
            revert ErrorNullAddress();
        }

        geniAddress = _geniAddress;
        minersAddress = _minersAddress;
        auctionAddress = _auctionAddress;
        calendarAddress = _calendarAddress;
        stabilityAddress = _stabilityAddress;
        penaltyAddress = _penaltyAddress;

        _geniContract = IGenius(_geniAddress);
        _auctionContract = IAuction(_auctionAddress);
        _minersContract = IMiners(_minersAddress);
        _calendarContract = ICalendar(_calendarAddress);
        _stabilityContract = IStability(_stabilityAddress);
        _penaltyContract = IPenalty(_penaltyAddress);
    }

    modifier onlyGenius() {
        require(
            msg.sender == auctionAddress ||
            msg.sender == calendarAddress ||
            msg.sender == geniAddress ||
            msg.sender == minersAddress ||
            msg.sender == stabilityAddress
        ,
         "u");
        _;
    }

    /**
     * @dev external function to stake specific token with token id and quantity from current edition
     * @param _tokenId token id
     * @param _qty token amount / quantity
     */
    function stake(uint256 _tokenId, uint256 _qty) external nonReentrant {
        //TODO should check if _tokenId is coming from the current edition contract or not
        uint256 editionId = editionList.length - 1;
        Staker memory staker = stakers[editionId][msg.sender];
        if (staker.amountStaked > 0) {
            //NOTE will we need to do that later?
            // uint256 rewards = calculateRewards(msg.sender);
            // stakers[editionId][msg.sender].unclaimedRewards += rewards;
        } else {
            stakersArray[editionId].push(msg.sender);
        }
        _stake(editionId, _tokenId, _qty);
        stakers[editionId][msg.sender].amountStaked += _qty;
        stakers[editionId][msg.sender].timeOfLastUpdate = block.timestamp;
    }

    /**
     * @dev internal function to stake specific token with token id and quantity from the edition given
     * @param _editionId edition id
     * @param _tokenId token id
     * @param _qty token amount / quantity
     */
    function _stake(uint256 _editionId, uint256 _tokenId, uint256 _qty) internal {

        // if (currentEditionContract.ownerOf(_tokenId) != msg.sender) {
        //     revert NotTokenOwnerForStake();
        // }
        currentEditionContract.safeTransferFrom(msg.sender, address(this), _tokenId, _qty, "0x00");
        stakerAddress[_editionId][_tokenId] = msg.sender;
    }


    /**
     * @dev public function to unstake specific token with token id and quantity from current edition
     * @param _tokenId token id
     * @param _qty token amount / quantity
     */
    function unstake(uint256 _tokenId, uint256 _qty) external nonReentrant {
        //TODO should check if _tokenId is coming from the current edition contract or not
        // TODO will we need to do it later?
        // uint256 rewards = calculateRewards(msg.sender);
        // stakers[_editionId][msg.sender].unclaimedRewards += rewards;
        uint256 editionId = editionList.length - 1;
        _unstake(editionId, _tokenId, _qty);
        stakers[editionId][msg.sender].amountStaked -= _qty;
        stakers[editionId][msg.sender].timeOfLastUpdate = block.timestamp;
    }

    /**
     * @dev internal function to unstake specific token with token id and quantity from the edition
     * @param _editionId edition id
     * @param _tokenId token id
     * @param _qty token amount / quantity
     */
    function _unstake(uint256 _editionId, uint256 _tokenId, uint256 _qty) internal {
        if (stakers[_editionId][msg.sender].amountStaked == 0) {
            revert HasNoStakedToken();
        }

        if (stakerAddress[_editionId][_tokenId] != msg.sender) {
            revert NotOwnerOfStakedToken();
        }
        currentEditionContract.safeTransferFrom(address(this), msg.sender, _tokenId, _qty, "0x00");
        stakerAddress[_editionId][_tokenId] = address(0);
        if (stakers[_editionId][msg.sender].amountStaked == 0) {
            for (uint256 i; i < stakersArray[_editionId].length; ++i) {
                if (stakersArray[_editionId][i] == msg.sender) {
                    stakersArray[_editionId][i] = stakersArray[_editionId][
                        stakersArray[_editionId].length - 1
                    ];
                    stakersArray[_editionId].pop();
                }
            }
        }
    }

    /**
     * @dev Handles the receipt of a single ERC1155 token type. This function is
     * called at the end of a `safeTransferFrom` after the balance has been updated.
     *
     * NOTE: To accept the transfer, this must return
     * `bytes4(keccak256("onERC1155Received(address,address,uint256,uint256,bytes)"))`
     * (i.e. 0xf23a6e61, or its own function selector).
     *
     * @param operator The address which initiated the transfer (i.e. msg.sender)
     * @param from The address which previously owned the token
     * @param id The ID of the token being transferred
     * @param value The amount of tokens being transferred
     * @param data Additional data with no specified format
     * @return `bytes4(keccak256("onERC1155Received(address,address,uint256,uint256,bytes)"))` if transfer is allowed
     */
    function onERC1155Received(
        address operator,
        address from,
        uint256 id,
        uint256 value,
        bytes calldata data
    ) external pure override returns (bytes4) {
        return IERC1155Receiver.onERC1155Received.selector;
    }

    /**
     * @dev Handles the receipt of a multiple ERC1155 token types. This function
     * is called at the end of a `safeBatchTransferFrom` after the balances have
     * been updated.
     *
     * NOTE: To accept the transfer(s), this must return
     * `bytes4(keccak256("onERC1155BatchReceived(address,address,uint256[],uint256[],bytes)"))`
     * (i.e. 0xbc197c81, or its own function selector).
     *
     * @param operator The address which initiated the batch transfer (i.e. msg.sender)
     * @param from The address which previously owned the token
     * @param ids An array containing ids of each token being transferred (order and length must match values array)
     * @param values An array containing amounts of each token being transferred (order and length must match ids array)
     * @param data Additional data with no specified format
     * @return `bytes4(keccak256("onERC1155BatchReceived(address,address,uint256[],uint256[],bytes)"))` if transfer is allowed
     */
    function onERC1155BatchReceived(
        address operator,
        address from,
        uint256[] calldata ids,
        uint256[] calldata values,
        bytes calldata data
    ) external pure override returns (bytes4) {
        return IERC1155Receiver.onERC1155BatchReceived.selector;
    }

    /**
     * @dev See {IERC165-supportsInterface}.
     */
    function supportsInterface(bytes4 interfaceId)
        public
        view
        virtual
        override(IERC165)
        returns (bool)
    {
        return
            interfaceId == type(IERC1155).interfaceId;
    }
}

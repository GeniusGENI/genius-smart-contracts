// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721Receiver.sol";
import "./nft/EditionAbstract.sol";

error LiveEdition(uint256 passedTime);
error NoExistTokenIdInEdition();
error NotTokenOwnerForStake();
error HasNoStakedToken();
error NotOwnerOfStakedToken();

interface IGenius {
    function setGnftContract(address gnftAddress) external;
}

interface IMiners {}

interface IStability {}

contract Gnft is IERC721Receiver, ReentrancyGuard, Ownable {
    uint256 constant PHI_PRECISION = 10**27;
    uint256 constant MAX_UINT =
        0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;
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
    // IGenius public geniContract;

    address public minersAddress;
    // IMiners public minersContract;

    address public stabilityAddress;
    // IStability public stabilityContract;

    Edition public currentEdition;

    constructor(
        address _geniAddress,
        address _minersAddress,
        address _stabilityAddress
    ) {
        geniAddress = _geniAddress;
        minersAddress = _minersAddress;
        stabilityAddress = _stabilityAddress;

        IGenius(_geniAddress).setGnftContract(address(this));
    }

    function newEdition(address _newEditionAddress) external onlyOwner {
        //TODO we will implement newEdition according to the guid on Lucid chart
        uint256 p = block.timestamp - currentEdition.startTime;
        if (p < 90 days) {
            revert LiveEdition({passedTime: p});
        }

        Edition memory _newEdition = Edition({
            editionAddress: _newEditionAddress,
            startTime: block.timestamp
        });
        currentEdition = _newEdition;
        editionList.push(currentEdition);
    }

    function emergencyUpdateEdition(address _newEditionAddress)
        external
        onlyOwner
    {
        currentEdition.editionAddress = _newEditionAddress;
        currentEdition.startTime = block.timestamp;
    }

    function mintNft(address _recipient) external onlyOwner {
        // Generate random number for token Id
        // TODO how to determine tokenId, currently it's selected in random
        // TODO how to determine meta data
        uint256 tokenId = _random(MAX_UINT);
        tokenEditionInfo[tokenId] = currentEdition;
        EditionAbstract(currentEdition.editionAddress).mint(
            _recipient,
            tokenId
        );
    }

    function stake(uint256 _tokenId) external nonReentrant {
        if (_edition(_tokenId).editionAddress == address(0)) {
            revert NoExistTokenIdInEdition();
        }
        uint256 editionId = editionList.length - 1;
        Staker memory staker = stakers[editionId][msg.sender];
        if (staker.amountStaked > 0) {
            //NOTE will we need to do that later?
            // uint256 rewards = calculateRewards(msg.sender);
            // stakers[editionId][msg.sender].unclaimedRewards += rewards;
        } else {
            stakersArray[editionId].push(msg.sender);
        }
        _stake(editionId, _tokenId);
        stakers[editionId][msg.sender].amountStaked += 1;
        stakers[editionId][msg.sender].timeOfLastUpdate = block.timestamp;
    }

    function _stake(uint256 _editionId, uint256 _tokenId) internal {
        EditionAbstract editionContract = EditionAbstract(
            editionList[_editionId].editionAddress
        );

        if (editionContract.ownerOf(_tokenId) != msg.sender) {
            revert NotTokenOwnerForStake();
        }
        editionContract.safeTransferFrom(msg.sender, address(this), _tokenId);
        stakerAddress[_editionId][_tokenId] = msg.sender;
    }

    function unstake(uint256 _tokenId) external nonReentrant {
        if (_edition(_tokenId).editionAddress == address(0)) {
            revert NoExistTokenIdInEdition();
        }
        // TODO will we need to do it later?
        // uint256 rewards = calculateRewards(msg.sender);
        // stakers[_editionId][msg.sender].unclaimedRewards += rewards;
        uint256 editionId = editionList.length - 1;
        _unstake(editionId, _tokenId);
        stakers[editionId][msg.sender].amountStaked -= 1;
        stakers[editionId][msg.sender].timeOfLastUpdate = block.timestamp;
    }

    function _unstake(uint256 _editionId, uint256 _tokenId) internal {
        if (stakers[_editionId][msg.sender].amountStaked == 0) {
            revert HasNoStakedToken();
        }

        if (stakerAddress[_editionId][_tokenId] != msg.sender) {
            revert NotOwnerOfStakedToken();
        }
        EditionAbstract editionContract = EditionAbstract(
            editionList[_editionId].editionAddress
        );
        editionContract.safeTransferFrom(address(this), msg.sender, _tokenId);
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

    function edition(uint256 tokenId) external view returns (Edition memory) {
        return _edition(tokenId);
    }

    /// @notice generates a random number that is as large as PHI_PRECISION
    function randomPHI() external view returns (uint256) {
        return _random(PHI_PRECISION);
    }

    /// @notice generates a random number that is as large as maximum of uint256
    function randomUint() external view returns (uint256) {
        return _random(MAX_UINT);
    }

    /// @notice generates a random number that is as large as maximum of number given
    function randomNumber(uint256 _number) external view returns (uint256) {
        return _random(_number);
    }

    function _edition(uint256 _tokenId) internal view returns (Edition memory) {
        return tokenEditionInfo[_tokenId];
    }

    /// @dev calculates a random number between 0 - number
    function _random(uint256 _number) internal view returns (uint256) {
        return
            uint256(
                keccak256(
                    abi.encodePacked(
                        block.timestamp,
                        block.difficulty,
                        msg.sender
                    )
                )
            ) % _number;
    }

    function onERC721Received(
        address operator,
        address from,
        uint256 tokenId,
        bytes calldata data
    ) external pure override returns (bytes4) {
        return IERC721Receiver.onERC721Received.selector;
    }
}

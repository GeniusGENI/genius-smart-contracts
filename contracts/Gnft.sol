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
    //NOTE defines interfaces, here
}

interface IMiners {}

interface IStability {}

interface IPenalty {
    function minerWeight(uint256 weight) external view returns (uint256);
}

contract Gnft is IERC721Receiver, ReentrancyGuard, Ownable {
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
    // IGenius public geniContract;

    address public minersAddress;
    // IMiners public minersContract;

    address public stabilityAddress;
    // IStability public stabilityContract;

    address public penaltyAddress;
    IPenalty _penaltyContract;

    Edition public currentEdition;

    EditionAbstract public currentEditionContract;

    constructor(
        address _geniAddress,
        address _minersAddress,
        address _stabilityAddress,
        address _penaltyAddress
    ) {
        geniAddress = _geniAddress;
        minersAddress = _minersAddress;
        stabilityAddress = _stabilityAddress;
        
        penaltyAddress = _penaltyAddress;
        _penaltyContract = IPenalty(_penaltyAddress);
    }
    modifier onlyContracts() {
        require(
            msg.sender == geniAddress ||
            msg.sender == minersAddress ||
            msg.sender == stabilityAddress ||
            msg.sender == penaltyAddress
        ,
         "Ownable: caller is not the owner");
        _;
    }

    /**
     * @notice add a new edition
     * @dev called by only owner
     * @param _newEditionAddress address of a new edition
     */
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
        currentEditionContract = EditionAbstract(_newEditionAddress);
        editionList.push(currentEdition);
    }

    /**
     * @notice update the edition with a new one
     * @dev called by only owner
     * @param _newEditionAddress address of a new edition
     */
    function emergencyUpdateEdition(address _newEditionAddress)
        external
        onlyOwner
    {
        currentEdition.editionAddress = _newEditionAddress;
        currentEdition.startTime = block.timestamp;
        currentEditionContract = EditionAbstract(_newEditionAddress);
    }

    /**
     * @notice mint NFT with salt
     * @dev called by only owner
     * @param _recipient address of a new edition
     * @param _nextSalt salt for randomization
     */
    function mintNft(address _recipient, uint256 _nextSalt) external onlyContracts
        returns (uint256 tokenId){
        // TODO: Dai

        // STEP 1: use the random function to get a random number
        // (copy it over from Auction.sol) -- start with _nextSalt++.
        uint256 rx = _random(_nextSalt) % MAX_MINT_X;
        // STEP 2: get a second number by using the random number function
        // by passing the first random number as the nonce.  Use _nextSalt++.
        uint256 ry = _random(_nextSalt) % MAX_MINT_Y;
        // STEP 3: call the edition's "public mint" function, which will
        // use random number 1 and 2 to select the card from the 2-dimensional
        // mapping that is found within the Edition.
        
        // NOTE r1 and r2 should be restricted with MAX values
        // because they occur overflow when generating tokenId within edition's mint function
        // determine how to generate token id from r1 and r2 within edition's mint function
        tokenId = currentEditionContract.mint(_recipient, 1, rx, ry);

        tokenEditionInfo[tokenId] = currentEdition;
    }

    // TODO: i believe it is better that all editions control how the
    // staking and unstaking happens.  Therefore, the abstract contract
    // should include a stake and unstake function for the edition to
    // implement.  Therefore, whenever we call stake and unstake, we will
    // call it from the Edition instead.
    //
    // how about to save to the controller data--for the end user--all of the
    // editions that the EOA has an NFT for?  if we save the editions, we
    // can then query the NFTs they have... instead of wasting so much
    // processing by querying every single edition (there could be HUNDREDS)
    // just to find the editions that the end user owns :)  this can be an
    // easy push/pop mapping called "userEditions".
    function stake(uint256 _tokenId, uint256 _qty) external nonReentrant {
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
        _stake(editionId, _tokenId, _qty);
        stakers[editionId][msg.sender].amountStaked += _qty;
        stakers[editionId][msg.sender].timeOfLastUpdate = block.timestamp;
    }

    function _stake(uint256 _editionId, uint256 _tokenId, uint256 _qty) internal {

        // if (currentEditionContract.ownerOf(_tokenId) != msg.sender) {
        //     revert NotTokenOwnerForStake();
        // }
        currentEditionContract.safeTransferFrom(msg.sender, address(this), _tokenId, _qty, "0x00");
        stakerAddress[_editionId][_tokenId] = msg.sender;
    }

    function unstake(uint256 _tokenId, uint256 _qty) external nonReentrant {
        if (_edition(_tokenId).editionAddress == address(0)) {
            revert NoExistTokenIdInEdition();
        }
        // TODO will we need to do it later?
        // uint256 rewards = calculateRewards(msg.sender);
        // stakers[_editionId][msg.sender].unclaimedRewards += rewards;
        uint256 editionId = editionList.length - 1;
        _unstake(editionId, _tokenId, _qty);
        stakers[editionId][msg.sender].amountStaked -= _qty;
        stakers[editionId][msg.sender].timeOfLastUpdate = block.timestamp;
    }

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

    /**
     * @dev    Calculates a secure-ish random 256-bit number.
     * @param  _salt  when multiple random numbers are necessary, this is used
     *                to add some randomness.  This is important because within
     *                a single transaction, the random number will be exactly
     *                the same without this _salt.
     */
    function _random(uint256 _salt) internal view returns (uint256) {
        // TODO: does the _salt need to be a smaller size to fit in the ABI
        // encoded packing?  If so, we gotta trim it down from the 256... :D
        return uint256(
            keccak256(
                abi.encodePacked(
                    block.timestamp,
                    block.difficulty,
                    msg.sender,
                    _salt
                )
            )
        );
    }

    /**
     * @dev     You tell the function the "probability" that something will
     *          happen, and this function tells you if it happened :)
     * @param   chances How many chances of successes will there be out of the entire...
     * @param   totals ...range of precision totals?
     * @param   weight will the weight be based on?  Use "0" for no weight.
     * @param   nonce "nonce" so that if this function is called multiple times
     *          within a transaction, the random number will be different each
     *          time this function is invoked.
     * @return  Whether the probability test was succcessful :)
     */
    function _probability(uint256 chances, uint256 totals, uint256 weight, uint256 nonce)
        internal view returns (bool)
    {
        // STEP 1: increase the weight of the chances if necessary.
        if (weight > 0) {
            chances = chances * _penaltyContract.minerWeight(weight)
                / PENALTY_COUNTER_PRECISION;
        }

        if (chances >= totals) {
            return true;
        }

        // NOTE: beyond this point, chances < totals, and therefore, it is not
        // possible for chances to be equal to or greater than totals, resulting
        // in an overflow.

        // STEP 2: Find a random number between 0 and the totals.
        uint256 random = _random(nonce) % totals;

        // STEP 3: Is the random number within the probability range of chance?
        // The minimum that (totals - chances) will be is 1, so therefore, if
        // the random number is 0, then the return value will be false.  In the
        // situation where this is a "1 in X" chance, "random" must be 0 in
        // order for the logical expression (below) to be true.
        return random >= totals - chances;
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

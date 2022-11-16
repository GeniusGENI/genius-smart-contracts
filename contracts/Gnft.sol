// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";
import "./nft/EditionAbstract.sol";

error LiveEdition(uint256 passedTime);
error NoExistTokenIdInEdition();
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

contract Gnft is IERC1155Receiver, ReentrancyGuard {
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

    address oaGrantor;
    address oaDeployer;

    constructor(
        address _oaGrantor,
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
        
        oaGrantor = _oaGrantor;
        oaDeployer = msg.sender;
    }

    /**
     * @dev allows only Genius contracts
     */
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
     * @dev allows only oaGrantor or oaDeployer
     */
    modifier onlyGrantors() {
        require(
            msg.sender == oaGrantor ||
            msg.sender == oaDeployer
        ,
        "u");
        _;
    }


    function setOaGrantor(address grantorAddress) external {
        require(msg.sender == geniAddress, "u");
        oaGrantor = grantorAddress;
    }

    /**
     * @dev According to OpenSea's documentation, this function must return
     *      a URL for the "Storefront-level metadata for your [ERC-1155]
     *      contract."  Therefore, I believe that this code should be placed
     *      on each EditionXXX.sol contract, right?  If that is the case,
     *      how can we enforce that this function is ALWAYS executed for all
     *      EditionXXX.sol contracts?
     *
     * https://docs.opensea.io/docs/contract-level-metadata
     */
    function contractURI() public view returns (string memory) {
        // TODO: update to IPFS metadata.
        return "https://metadata-url.com/my-metadata";

        // TODO: the metadata must contain...
        // TODO: replace 'image' with a high-quality IPFS of the Genius Logo (SVG).
        // TODO: external link: hmm, which site?
        // TODO: replace fee_recipient with the deployed Genius contract.
        //       But how will we know that before deploying?  I added this
        //       question to our "deployment discussion".
//        {
//            "name": "Genius Collectibles",
//            "description": "Genius Collectibles are adorable aquatic beings primarily for demonstrating what can be done using the OpenSea platform. Adopt one today to try out all the OpenSea buying, selling, and bidding feature set.",
//            "image": "external-link-url/image.png",
//            "external_link": "https://geni.app",
//            "seller_fee_basis_points": 1618, # Indicates a 16.18% seller fee (Seller PHI).
//            "fee_recipient": "0xA97xxxxxxxxxxxxxxxxxxxxxxxxxxxxC54C2D721" # Set to the deployed Genius contract address.
//        }
    }

    /**
     * @notice add a new edition
     * @dev called by only owner
     * @param _newEditionAddress address of a new edition
     */
    function newEdition(address _newEditionAddress) external onlyGrantors {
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
        onlyGrantors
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
    function mintNft(address _recipient, uint256 _nextSalt) external onlyGenius nonReentrant
        returns (uint256){
        // TODO: Dai

        // STEP 1: use the random function to get a random number
        // (copy it over from Auction.sol) -- start with _nextSalt++.
        uint256 rx = _random(_nextSalt);
        // STEP 2: get a second number by using the random number function
        // by passing the first random number as the nonce.  Use _nextSalt++.
        uint256 ry = _random(_nextSalt);
        // STEP 3: call the edition's "public mint" function, which will
        // use random number 1 and 2 to select the card from the 2-dimensional
        // mapping that is found within the Edition.
        
        // NOTE r1 and r2 should be restricted with MAX values
        // because they occur overflow when generating tokenId within edition's mint function
        // determine how to generate token id from r1 and r2 within edition's mint function
        (uint256 tokenId, uint8 r, uint8 v) = currentEditionContract.mint(_recipient, 1, rx, ry);
        tokenEditionInfo[tokenId] = currentEdition;
        return tokenId;
    }

    /**
     * @dev external function to get edition info from token ID
     * @param tokenId token id
     * @return Edition information
     */
    function edition(uint256 tokenId) external view returns (Edition memory) {
        return _edition(tokenId);
    }

    /**
     * @dev internal function to get edition info from token ID
     * @param _tokenId token id
     * @return Edition information
     */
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

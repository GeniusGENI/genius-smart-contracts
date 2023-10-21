// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";
import "./EditionAbstract.sol";
import "../GeniusCore.sol";

error ErrorNullAddress();
error ErrorNotGrantor();
error ErrorNotGenius();
error ErrorNotAllowed();
// TODO V2: removed because it's not used.
//error ErrorTokenTransfer();
error ErrorEditionIndex();

interface IGenius {
    function oaBeneficiary() external view returns (address);
    function oaGrantor() external view returns (address);
}

// TODO V2: removed because these are not in use
//interface IMiners {}
//
//interface IAuction {}
//
//interface ICalendar {}
//
//interface IStability {}

// TODO V2: when _probability is removed, we do not need this any more.
interface IPenalty {
    function minerWeight(uint256 weight) external view returns (uint256);
}

interface IEdition {
    function burn(address _account, uint256 _id, uint256 _amount) external;
}

contract NftController is GeniusCore, IERC1155Receiver {
    // Events
    event NewEdition(
        address indexed newEditionAddress,
        uint256 indexed editionId,
        uint256 launchTime
    );

    // Penalty Counter Precision: 10 ** 12
// TODO: btw I do not believe this is used... should probably remove it ;D
    uint256 internal constant PENALTY_COUNTER_PRECISION = 1000000000000;

// TODO V2:
// ...where are we using this...?
//    uint256 constant MAX_UINT =
//        0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;

// TODO V2: these aren't used...remove them
//    uint256 constant MAX_MINT_X = 10**9;
//    uint256 constant MAX_MINT_Y = 10**9;

    struct Edition {
        address editionAddress;
        uint56 id;
        uint40 startTime;
    }

// TODO V2: set the initial values for editionList / editionIds based on the
// sanitized data from the Genius v1 GENFT Controller contract.
    mapping(uint256 => Edition) public editionList;
// TODO V2: do we really need this? refactor plz?
    mapping(address => uint256) public editionIds;
// TODO V2: do we really need this? refactor plz?
    uint256 _editionCounter;

    address public geniAddress;
    address public minersAddress;
    address public stabilityAddress;
    address public auctionAddress;
    address public calendarAddress;
// TODO V2: when _probability is removed, we do not need this any more.
    address public penaltyAddress;

    IGenius _geniContract;
// TODO V2: when _probability is removed, we do not need this any more.
    IPenalty _penaltyContract;

    // TODO V2: remove these? I don't get it... the contract items below are not
    // in use by the GENFT Controller contract.
//    IMiners _minersContract;
//    IStability _stabilityContract;
//    IAuction _auctionContract;
//    ICalendar _calendarContract;

    Edition public currentEdition;
    // TODO V2: these variables will only be available for V2.  This helps save
    // a lot of gas :)
    address public currentEditionAddress;

    EditionAbstract public currentEditionContract;

    // mapping variable to check if the _recipient received a NFT in current
    // block with the same "salt" for the hash.  The value stored in this
    // mapping is the salt used.
    mapping(address => mapping(uint256 => uint256)) public oneUserSaltPerBlock;
// TODO: WAIT...this is expensive AF.  Is there a better way to do this?
// like JUST STORE THE BLOCK NUMBER??? :D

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
        _penaltyContract = IPenalty(_penaltyAddress);
//        _auctionContract = IAuction(_auctionAddress);
//        _minersContract = IMiners(_minersAddress);
//        _calendarContract = ICalendar(_calendarAddress);
//        _stabilityContract = IStability(_stabilityAddress);
    }

    /**
     * @dev allows only Genius contracts
     */
// TODO V2: this is only used once.  do we really need it?
    modifier onlyGenius() {
        if (
            msg.sender != auctionAddress &&
            msg.sender != calendarAddress &&
            msg.sender != geniAddress &&
            msg.sender != minersAddress &&
            msg.sender != stabilityAddress
        ) {
            revert ErrorNotGenius();
        }
        _;
    }

    /**
     * @notice add a new edition
     * @dev called by only owner, edition id starts from 1
     * @param _newEditionAddress address of a new edition
     */
    function newEdition(address _newEditionAddress) external nonReentrant {
        if (_newEditionAddress == address(0)) revert ErrorNullAddress();
        // TODO V2:
        // Revert if the new edition is the same as the old edition.
        if (msg.sender != _geniContract.oaGrantor()) {
            revert ErrorNotGrantor();
        }

// TODO V2: this can be majorly refactored.  When adding a new edition,
// All we need to do is 1) add it to the mapping, and 2) add it to a historical
// and sequential record of all GENFT editions ever created.
        _editionCounter++;
        Edition memory _newEdition = Edition({
            editionAddress: _newEditionAddress,
            id: uint56(_editionCounter),
            startTime: uint40(block.timestamp)
        });

        if (address(currentEditionContract) != address(0)) {
            currentEditionContract.setExpired(block.timestamp);
        }

        currentEdition = _newEdition;
        // TODO V2: save the current edition address for easier and tx cost-
        // efficient access.
        currentEditionAddress = _newEditionAddress;
        currentEditionContract = EditionAbstract(_newEditionAddress);
        editionIds[_newEditionAddress] = _editionCounter;
        editionList[_editionCounter] = _newEdition;

        emit NewEdition(_newEditionAddress, _editionCounter, block.timestamp);
    }

// TODO V2: we need a function that will "expel" an edition.  This will be
// useful for editions that were launched and happen to have a SERIOUS issue
// with the contract, or vulnerability.  Here's the process:
//
// Step 1A: is it the latest edition? then pop it off!
// Step 1B: ...so that the latest edition is set to the prior edition.

// TODO V2: let's have a function that handles "transfers" :)

    /**
     * @dev A gate to burn the latest edition of GENFTs.  This gate allows
     * anyone to burn the latest edition of GENFTs through the known audited
     * Genius contracts.
     */
    function burnGenft(address owner, uint256 genftId) external nonReentrant {
        // TODO: does this even need to be nonReentrant? o.O
        try IEdition(currentEditionAddress).burn(msg.sender, genftId, 1) {
            // Woohoo!  It worked!
        }
        catch {
            // TODO: how can we only catch "EUnauthorized"?  Any other error should be unhandled and
            // revert as expected.  If the error is EUnauthorized, then we do the following:
            _v2miners.delegateBurnGenft(msg.sender, genftId);
        }
    }

    /**
     * @dev Claims the NFT that was minted.
     */
    function claimNft() external nonReentrant {
        // heh.
    }

    /**
     * @notice mint NFT with salt
     * @dev called by only owner
     * @param _recipient address of a new edition
     * @param _salt salt for randomization
     */
    function mintNft(
        address _recipient,
        uint256 _salt
    ) external onlyGenius nonReentrant returns(uint256) {
        // 2 versions of minting:
        // mint RIGHT NOW (less random)

        // TODO V2:
        // perhaps we should just NOT allow a salt of 0 to be used?
        // we can throw a revert message... and hopefully this will help
        // developers while they are developing!
        if (oneUserSaltPerBlock[_recipient][block.number] == _salt) {
            return 0;
        }
        oneUserSaltPerBlock[_recipient][block.number] = _salt;

        unchecked {
        // STEP 1: use the random function to get a random number
        // (copy it over from Auction.sol) -- start with _nextSalt++.
        uint256 rx = _random(_recipient, _salt++);

        // STEP 2: get a second number by using the random number function
        // by passing the first random number as the nonce.  Use _nextSalt++.
        uint256 ry = _random(_recipient, _salt++);

        // STEP 3: call the edition's "public mint" function, which will
        // use random number 1 and 2 to select the card from the 2-dimensional
        // mapping that is found within the Edition.
        // NOTE: r1 and r2 should be restricted with MAX values
        // because they occur overflow when generating tokenId within edition's mint function
        // determine how to generate token id from r1 and r2 within edition's mint function
        (uint256 tokenId, uint8 r, uint8 v) = currentEditionContract.mint(
            _recipient, 1, rx, ry);

        return tokenId;
        } // end unchecked
    }

    /**
     * @dev    Calculates a secure-ish random 256-bit number.
     * @param account address used to generate a random number
     * @param salt  when multiple random numbers are necessary, this is used
     *                to add some randomness.  This is important because within
     *                a single transaction, the random number will be exactly
     *                the same without this _salt.
     */
    function _random(address account, uint256 salt) internal view returns (uint256) {
        unchecked {
        return uint256(
            keccak256(
                abi.encodePacked(
                    salt + block.timestamp,
                    blockhash(block.number),
                    account
                )
            )
        );
        } // end unchecked
    }

    /**
     * @dev     You tell the function the "probability" that something will
     *          happen, and this function tells you if it happened :)
     * @param   account address used for the calculation
     * @param   chances How many chances of successes will there be out of the entire...
     * @param   totals ...range of precision totals?
     * @param   weight will the weight be based on?  Use "0" for no weight.
     * @param   nonce "nonce" so that if this function is called multiple times
     *          within a transaction, the random number will be different each
     *          time this function is invoked.
     * @return  Whether the probability test was succcessful :)
     */
// TODO V2: this isn't used -.- remove it
    function _probability(address account, uint256 chances, uint256 totals, uint256 weight, uint256 nonce)
        internal view returns (bool)
    {
        unchecked {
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
        uint256 random = _random(account, nonce) % totals;

        // STEP 3: Is the random number within the probability range of chance?
        // The minimum that (totals - chances) will be is 1, so therefore, if
        // the random number is 0, then the return value will be false.  In the
        // situation where this is a "1 in X" chance, "random" must be 0 in
        // order for the logical expression (below) to be true.
        return random >= totals - chances;
        } // end unchecked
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
        override
        returns (bool)
    {
        return
            interfaceId == type(IERC1155).interfaceId;
    }

// TODO V2: remove this.  And btw, this contract is not "payable", so the
// native token functionality here is a waste...
//    /**
//     * @notice Claims ETH or ERC20 token balace existing in this contract to oaBeneficiary
//     * @dev oaBeneficiary or oaGrantor is allowed to call it
//     * @param tokenAddress ERC20 token address: ETH if it's address(0)
//     */
//    function claimToken(address tokenAddress) external {
//        // TODO V2: we may not even need this function any more since tokens
//        // are expected to be sent to the Royalty Receiver contract.  Consider
//        // having a 'claimToken' function for the Genius ERC20 contract since it
//        // is common for people to accidentally send tokens to there :D
//        // ...however, it will be a security issue if the GENI token itself can
//        // be 'claimed' because this is where the Sacrifice tokens are stored.
//        if (
//            msg.sender != _geniContract.oaBeneficiary() &&
//            msg.sender != _geniContract.oaGrantor()
//        ) {
//            revert ErrorNotAllowed();
//        }
//
//        if (tokenAddress == address(0)) {
//            uint256 amount = address(this).balance;
//            (bool success, ) = payable(_geniContract.oaBeneficiary()).call{value: amount}("");
//            if (!success) revert ErrorTokenTransfer();
//        } else {
//            IERC20 tokenContract = IERC20(tokenAddress);
//            uint256 amount = tokenContract.balanceOf(address(this));
//            tokenContract.transfer(_geniContract.oaBeneficiary(), amount);
//        }
//    }

    /**
     * @dev getter to edition by index given
     * @param index must be > 0
     * @return Edition struct
     */
    function getEditionByIndex(uint256 index) external view returns (Edition memory) {
        if (index == 0) {
            revert ErrorEditionIndex();
        }
        return editionList[index];
    }

    /**
     * @dev getter to eidtion by address given
     * @param editionAddress edition NFT contract address
     * @return Edition struct
     */
    function getEditionByAddress(address editionAddress) external view returns (Edition memory) {
        uint256 index = editionIds[editionAddress];
        if (index == 0) {
            revert ErrorEditionIndex();
        }
        return editionList[index];
    }

// TODO V2: prune editions OUT OF THE CONTRACT.  This is important in case an
// edition has been deployed and shown to be destructive to the ecosystem of
// Genius or introduces any level of vulnerability to the Genius ecosystem.
//
// Rules:
//      1. It *can* be the latest edition, but then the latest edition structure
//          must be reverted to the prior edition.
//      2. The edition cannot be older than 60 days. -- perhaps this variable
//          can be changed in the future by the Grantor?

    /**
     * @dev getter to next edition index
     * @return next edition index
     */
    function nextIndex() external view returns (uint256) {
        return _editionCounter + 1;
    }

// TODO V2:
// Need a function to determine if a contract address was a prior GENFT address.
// This will allow GENFTs to have "long lasting" permissions, such as allowing a
// Miner to be transferred within or without a GENFT.
}

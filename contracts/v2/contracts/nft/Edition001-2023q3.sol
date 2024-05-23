// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// This Genius Edition Contract is NOT LICENSED FOR COPYING.
// Genius (C) 2023. All Rights Reserved.
pragma solidity 0.8.4;

import "./GeniusAccessor.sol";
import "./StandardMint.sol";
import "./EditionAbstract.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-IERC20Permit.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/utils/Strings.sol";


contract Edition001V2 is EditionAbstract, ReentrancyGuard {
    using SafeERC20 for IERC20;

    /**
     * Edition custom errors
     */
    error ErrorNotHolder();
    error ErrorMerkleOrAlreadyClaimed();
    error ErrorInvalidGenius();
    error ErrorAlreadyUpgraded();

    event Convert(
        address indexed account,
        uint256[] tokenIds,
        uint256[] amounts
    );

    // rarity from token id
    mapping(uint256 => uint8) public tokenToRarity;
    // variety from token id
    mapping(uint256 => uint8) public tokenToVariety;

    // Varieties: maximum of 256 different varieties (8 bits) per rarity.
    uint256[] public VARIETIES = [
        // common (0)
        15,
        // uncommon (1)
        9,
        // common amped (2)
        15,
        // uncommon amped (3)
        9,
        // rare (4)
        6,
        // rare amped (5)
        6,
        // mythic (6)
        2,
        // mythic amped (7)
        2
    ];

    bytes32 internal constant MERKLE_ROOT =
        0xcad71776a60b1a4ca80bfa5452bfc50beeb645b7f64e97f5c464ef45a41d548d;

    address public packAddress;
    EditionAbstract public immutable editionsV1;

    // Once the upgrade is applied, this flag will prevent the contract from
    // being upgraded again.
    bool public contractLocked = false;

    // Tracks the account addresses that have received the Booster Pack reward
    // for converting the old Edition 001 GENFTs to the new version.  This will
    // remain public so that the DAPP is able to communicate to the end user
    // whether or not they are eligible to receive a free Booster Pack :)
    mapping(address => bool) public userReceivedConvertReward;

    // Tracks whether or not the account address has already claimed their free
    // GENFT reward.  Only Genius Sacrifice Participants get a free claim.  This
    // remains public so the DAPP can communicate to the end user whether or not
    // they are eligible.
    mapping(address => bool) public claimedFreeNft;
    // Future Consideration: for future GENFTs, allow the end user to mint a
    // free GENFT if they own any of the prior GENFTs! :)

    constructor(
        address _geniAddress,
        address _genftAddress,
        // The prior Genius Editions v1 ERC-1155 contract
        address _editionAddress,
        address _minersAddress,
        address _royaltyAddress,
        string memory _baseUri
    )
        EditionAbstract(
            "Genius Collectibles First Edition v2",
            "GENFT-001v2",
            "2",
            _geniAddress,
            _royaltyAddress,
            _baseUri
        )
    {
        if (_genftAddress == address(0) ||
            _minersAddress == address(0) ||
            _editionAddress == address(0)
        ) {
            revert ErrorNullAddress();
        }

        // Genius core contracts -- the Genius contract itself is set initially
        // in the Abstract class.
        genftAddress = _genftAddress;
        minersAddress = _minersAddress;

        // GENFT (independent from Genius) contracts
        editionsV1 = EditionAbstract(_editionAddress);

        _setTokenURI(
            BOOSTER_TOKEN_ID,
            "booster.json"
        );

        _setTokenURI(
            ULTIMATE_TOKEN_ID,
            "ultimate.json"
        );

        _setURIs();
        // NOTE: The examples below show how URIs are generated for opeansea
        // compatability.
        //
        // URI Example 1:
        // "ipfs://JGkARStQ5yBXgyfG2ZH3Jby8w6BgQmTRCQF5TrfB2hPjrD/Reserved.json"
        //
        // URI Example 2:
        // "ipfs://JGkARStQ5yBXgyfG2ZH3Jby8w6BgQmTRCQF5TrfB2hPjrD/0_1.json"

        // mint promotional copies of the booster and ultimate packs for the OA
        _mint(msg.sender, ULTIMATE_TOKEN_ID, 128, "0x00");
        _mint(msg.sender, BOOSTER_TOKEN_ID, 256, "0x00");
    }

    /**
     * @notice  public facing, shielded, and only Genius Grantor can set this
     * @notice  Pack contract address must be set before the Packs can be minted
     */
    function setPackAddress(address _packAddress) external {
        if (_packAddress == address(0)) revert ErrorNullAddress();
        if (packAddress != address(0)) revert ErrorUnauthorized();
        packAddress = _packAddress;
    }

    /**
     * @dev  Mints a specific GENFT based on its token ID, with data "0x00"
     * @param  beneficiary  the account that receives the specific GENFT
     * @param  tokenId  the specific GENFT ID (will not be randomly generated)
     * @param  quantity  the amount of packs the beneficiary will receive
     */
    function mintById(
        address beneficiary,
        uint256 tokenId,
        uint256 quantity
    ) external {
//        if (msg.sender != packAddress) {
//            revert ErrorUnauthorized();
//        }
        _mint(beneficiary, tokenId, quantity, "0x00");
    }

    // TODO remove this - only for dev
    function freeMint(
        address beneficiary,
        uint256 tokenId,
        uint256 quantity
    ) external {
        _mint(beneficiary, tokenId, quantity, "0x00");
    }

    /**
     * @dev  Gives 'burn' access for packs, which are burned when 'unpacked'
     * @param  account  the account that will have its packs burned
     * @param  packId  the ID of the pack to burn
     * @param  quantity  the quantity of packs to burn
     */
    function packBurn(
        address account,
        uint256 packId,
        uint256 quantity
    ) external {
//        if (msg.sender != packAddress) {
//            revert ErrorUnauthorized();
//        }
        _burn(account, packId, quantity);
    }

    /**
     * @dev  Check for EVIDENCE that the contract address is a Genius contract.
     */
    function _checkForGenius(address contractAddressToCheck) private view {
        try IGenius(contractAddressToCheck).PHI() returns (uint256 phi) {
            if (phi == 0) {
                revert ErrorInvalidGenius();
            }
        }
        catch {
            revert ErrorInvalidGenius();
        }
    }

    /**
     * @dev  locks contract's ability to be upgraded by the Grantor.
     */
    function lockContract() external {
        if (msg.sender != geniContract.oaGrantor()) {
            revert ErrorUnauthorized();
        }
        contractLocked = true;
    }

    /**
     * @dev  Allows the Grantor one chance to change/update the contract
     *       addresses.  This will be only for a future upgrade.
     * @param  _geniAddress  Genius ERC20 contract
     * @param  _genftControllerAddress  The GENFT Controller contract
     * @param  _minersAddress  The Genius Miners contract
     * @param  _auctionAddress  The Genius Auction address
     * @param  _calendarAddress  The Genius Auction address
     */
    function upgrade(
        address _geniAddress,
        address _genftControllerAddress,
        address _minersAddress,
        address _auctionAddress,
        address _calendarAddress
    ) external {
        // STEP 0: enforce that this function can only be called once.
        if (contractLocked) {
            revert ErrorAlreadyUpgraded();
        }

        // STEP 1: only the Genius Grantor (of the current Genius contract) can
        // call this.
        if (msg.sender != geniContract.oaGrantor()) {
            revert ErrorUnauthorized();
        }

        // STEP 2: verify all contracts.  They must have Genius-specific
        // functionality to pass verification.

        _checkForGenius(_geniAddress);
        _checkForGenius(_minersAddress);
        _checkForGenius(_genftControllerAddress);
        _checkForGenius(_auctionAddress);

        // When upgrading, these contracts *must* have a new contract address
        if (
            _geniAddress == geniAddress ||
            _genftControllerAddress == genftAddress ||
            _minersAddress == minersAddress ||
            _auctionAddress == auctionAddress ||
            _calendarAddress == calendarAddress
        ) {
            revert ErrorInvalidGenius();
        }

        // STEP 3: update the core Genius contracts to their upgraded version
        geniAddress = _geniAddress;
        genftAddress = _genftControllerAddress;
        minersAddress = _minersAddress;
        geniContract = IGenius(_geniAddress);

        // STEP 4: set addresses that did not need to be set upon construction.
        auctionAddress = _auctionAddress;
        calendarAddress = _calendarAddress;
    }

    /**
     * @dev set metadata for all NFTs, private function
     */
    function _setURIs() private {
        unchecked {
        for (uint8 rarity = 0; rarity < 8; rarity++) {
            for (uint8 variety = 0; variety < VARIETIES[rarity]; variety++) {
                _setTokenURI(
                    standardCalculateTokenId(rarity, variety),
                    string(abi.encodePacked(
                        Strings.toString(rarity),
                        "_",
                        Strings.toString(variety + 1),
                        ".json"
                    ))
                );
            } // end for variety
        } // end for rarity
        } // end unchecked
    }

    /**
     * @notice  mint ERC1155 token
     * @dev  virtual function, should be overriden in the implementation contract
     * should be called only by Gnft contract
     *
     * @param  to  receiver of the token
     * @param  quantity  of the token.  NOTE: this was redundant, and the value
     *                   1 will always be assumed to be the value passed through
     *                   to this function.
     * @param  rand1  random number 1
     * @param  rand2  random number 2
     */
    function mint(
        address to,
        // NOTE: Dai, quantity is always 1.  If we will never have the "mint"
        // function mint more than 1 quantity, then can we just remove this
        // parameter?
        //
        // "quantity" is always 1; however, this parameter remains here because
        // the Genius NFT Controller passes a value to this parameter.
        uint256 quantity,
        uint256 rand1,
        uint256 rand2
    )
        public
        override
        returns (
            uint256,
            uint8,
            uint8
        )
    {
        if (msg.sender != genftAddress) {
            revert ErrorUnauthorized();
        }
        // Quantity is always 1, and therefore it will not be passed to this
        // function for efficiency.
        return _genftMint(to, rand1, rand2);
    }

    // because the Edition Abstract wants it
    function mintDatAzz(address to, uint256 rand1, uint256 rand2)
        public override returns (uint256, uint8, uint8)
    {
        if (msg.sender != genftAddress) {
            revert ErrorUnauthorized();
        }
        // Quantity is always 1, and therefore it will not be passed to this
        // function for efficiency.
        return _genftMint(to, rand1, rand2);
    }

    /**
     * @notice  mints a GENFT ERC1155 token
     * @dev  private function, should be overriden in the implementation contract
     * should be called only by Gnft contract
     *
     * @param  to  receiver of the token
     * @param  rand1  random number 1
     * @param  rand2  random number 2
     */
    function _genftMint(
        address to,
        uint256 rand1,
        uint256 rand2
    )
        private
        returns (
            uint256,
            uint8,
            uint8
        )
    {
        // STEP 1: generate the token ID
        (uint256 tokenId, uint8 rarity, uint8 variety) = _genTokenId(
            rand1,
            rand2
        );
        // save for easy rarity/variety lookup by token ID
        if (0 == tokenToRarity[tokenId]) {
            tokenToRarity[tokenId] = rarity;
            tokenToVariety[tokenId] = variety;
        }
        _mint(to, tokenId, 1, "0x00");

        emit Mint(to, tokenId, 1, rarity, variety);
        return (tokenId, rarity, variety);
    }

    /**
     * @notice  generates token id from rx and ry
     * @dev  private function
     *
     * @param   rand1  random for rarity
     * @param   rand2  random for variety
     * @return  token  id must be a number > 0
     */
    function _genTokenId(uint256 rand1, uint256 rand2)
        private
        view
        returns (
            uint256,
            uint8,
            uint8
        )
    {
        // STEP 1: determine which variety of the rarity card will be selected.
        uint8 rarity = standardCalculateRarity(rand1);
        uint8 variety = uint8(rand2 % VARIETIES[rarity]);

        // STEP 2: calculate the TokenId. It can't be zero
        unchecked {
        return (
            standardCalculateTokenId(rarity, variety),
            rarity,
            variety
        );
        } // end unchecked
    }

    function mintFreeNft(
        address _recipient
    ) external nonReentrant returns (uint256) {
        (uint256 tokenId, , ) = _genftMint(
            _recipient,
            geniusRandom(_recipient, 8000000),
            geniusRandom(_recipient, 9000000)
        );
        return tokenId;
    }


    /**
     * @dev  converts the end user's First Edition GENFTs to the latest version
     */
    function convert() external nonReentrant {
        // check if user is a holder of Edition 001 v1 NFTs
        uint256[] memory tokenIds = editionsV1.tokensByAccount(msg.sender);
        if (tokenIds.length == 0) {
            revert ErrorNotHolder();
        }

        // create an account array with the same address for batch process
        address[] memory accounts = new address[](tokenIds.length);
        for (uint256 i = 0; i < tokenIds.length; ) {
            accounts[i] = msg.sender;
            unchecked { i++; }
        }

        // getting balances for token Ids.
        uint256[] memory amounts = editionsV1.balanceOfBatch(
            accounts,
            tokenIds
        );

        // Transfer the old GENFTs to the new contract edition001 v2.
        editionsV1.safeBatchTransferFrom(
            msg.sender,
            address(this),
            tokenIds,
            amounts,
            "0x00"
        );

        // minting new tokens with the same token ids and amounts
        _mintBatch(msg.sender, tokenIds, amounts, "0x00");

        // mint booster pack if this is the user's first time converting.
        if (!userReceivedConvertReward[msg.sender]) {
            _mint(msg.sender, BOOSTER_TOKEN_ID, 1, "0x00");
            userReceivedConvertReward[msg.sender] = true;
        }
        emit Convert(msg.sender, tokenIds, amounts);
    }

    /**
     * @notice  claim the sacrifice participant's free Genius NFT.
     * @dev  called by only owner
     *
     * @param  _recipient address of a new edition
     * @param  _sacGrantAmount  the amount of Genitos granted as a result of the
     *                          end user's sacrifice.
     * @param  _merkleProof array of hashes up the merkleTree
     */
    function claimFreeNft(
        address _recipient,
        uint256 _sacGrantAmount,
        bytes32[] calldata _merkleProof
    ) external nonReentrant returns (uint256) {
        if (claimedFreeNft[_recipient] ||
            !verifyMerkleProof(_recipient, _sacGrantAmount, _merkleProof))
        {
            revert ErrorMerkleOrAlreadyClaimed();
        }
        claimedFreeNft[_recipient] = true;

        (uint256 tokenId, , ) = _genftMint(
            _recipient,
            geniusRandom(_recipient, 8000000),
            geniusRandom(_recipient, 9000000)
        );
        return tokenId;
    }

    function mintBoosterPack(address _recipient) external {
        _mint(_recipient, BOOSTER_TOKEN_ID, 1, "0x00");
    }

    function mintUltimatePack(address _recipient) external {
        _mint(_recipient, ULTIMATE_TOKEN_ID, 1, "0x00");
    }

    /**
     * @dev Claims GENFT
     * @param destination is the claimant, based on off chain data
     * @param amount claimant's amount of GENFT to mint
     * @param merkleProof array of hashes up the merkleTree
     */
    function verifyMerkleProof(
        address destination,
        uint256 amount,
        bytes32[] calldata merkleProof
    ) private pure returns (bool) {
        bytes32 node = keccak256(abi.encodePacked(destination, amount));
        return MerkleProof.verify(merkleProof, MERKLE_ROOT, node);
    }

}

// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "./EditionAbstract.sol";

interface IGenius {
    function oaGrantor() external view returns (address);

    function oaBeneficiary() external view returns (address);
}

interface IStability {
    function existingCollaterals(address colToken) external view returns (bool);

    function activeCollaterals(address colToken) external view returns (bool);
}

contract Edition001 is EditionAbstract {
    using SafeERC20 for IERC20;

    /**
     * Edition custom errors
     */
    error ErrorNonMintSetting();
    error ErrorInvalidCollateral();
    error ErrorInsufficientDeposit();
    error ErrorUnknown();
    error ErrorEditionExpired();
    error MustWaitAnotherBlock();

    /**
     * Edition custom Events
     */
    event MintUltimatePacks(address indexed to, uint256 tokenId, uint256 quantity);
    event MintBoosterPacks(address indexed to, uint256 tokenId, uint256 quantity);
    event UnpackUltimate(
        address indexed to, uint256 quantity, 
        uint256[] tokens, uint8[] rarities, uint8[] varieties
    );
    event UnpackBooster(
        address indexed to, uint256 quantity, 
        uint256[] tokens, uint8[] rarities, uint8[] varieties
    );

    /**
     * Rarity Constants
     */

    // PHI^-3
    uint256 public constant PHI_NPOW_3 = 236067977499789696409173668;
    // PHI^-6
    uint256 public constant PHI_NPOW_6 = 55728090000841214363305325;
    // PHI^-7 = 0.034441853748633026659628846753295530364019337474917
    uint256 private constant PHI_NPOW_7 = 34441853748633026659628846;
    // PHI^-10 = 0.0081306187557833487477241098899035253829951106830425
    uint256 private constant PHI_NPOW_10 = 8130618755783348747724109;
    // PHI^-11 = 0.0050249987406414902082282585417924771075170027128947
    uint256 private constant PHI_NPOW_11 = 5024998740641490208228258;

    // these numbers are all based on
    uint256 public constant MAX_MYTHIC_AMPED = PHI_NPOW_11;
    uint256 public constant MAX_MYTHIC = MAX_MYTHIC_AMPED + PHI_NPOW_10;
    uint256 public constant MAX_RARE_AMPED = MAX_MYTHIC + PHI_NPOW_10;
    uint256 public constant MAX_RARE = MAX_RARE_AMPED + PHI_NPOW_7;
    uint256 public constant MAX_UNCOMMON_AMPED = MAX_RARE + PHI_NPOW_7;
    uint256 public constant MAX_COMMON_AMPED = MAX_UNCOMMON_AMPED + PHI_NPOW_6;
    uint256 public constant MAX_UNCOMMON = MAX_COMMON_AMPED + PHI_NPOW_3;

    // Rarities: maximum of 256 different rarities (8 bits)
    uint8 private constant RARITY_COMMON = 0;
    uint8 private constant RARITY_UNCOMMON = 1;
    uint8 private constant RARITY_COMMON_AMPED = 2;
    uint8 private constant RARITY_UNCOMMON_AMPED = 3;
    uint8 private constant RARITY_RARE = 4;
    uint8 private constant RARITY_RARE_AMPED = 5;
    uint8 private constant RARITY_MYTHIC = 6;
    uint8 private constant RARITY_MYTHIC_AMPED = 7;

    // Varieties: maximum of 256 different varieties (8 bits) per rarity.
    uint256[] public VARIETIES = [
        // common (0)
        15,
        // uncommon (1)
        9,
        // common foil (2)
        15,
        // uncommon foil (3)
        9,
        // rare (4)
        6,
        // rare foil (5)
        6,
        // mythic (6)
        2,
        // mythic foil (7)
        2
    ];
    // how many nfts does an ultimate yield
    uint256 constant ULTIMATE_YIELD = 16;
    uint256 constant BOOSTER_YIELD = 4;

    address public stabilityAddress;

    IGenius geniContract;
    IStability stabilityContract;

    /**
     paymentToken: payment token address
     tokenIdForUltimate: token id for "ULTIMATE PACK"
     tokenIdForBooster: token id for "BOOSTER PACK"
     feeForUltimate: collateral amount cost to mint 1 "ULTIMATE PACK" NFT
     feeForBooster: collateral amount cost to mint 1 "BOOSTER PACK" NFT
     */
    struct MintSetting {
        address paymentToken;
        uint256 feeForUltimate;
        uint256 feeForBooster;
    }

    mapping(address => MintSetting) public mintSettings;
    mapping(address => bool) public settingConfigured;
    MintSetting[] public listMintCollaterals;
    mapping(address => mapping(uint256 => bool)) public oneUnpackPerBlock;

    constructor(
        address _geniAddress,
        address _genftAddress,
        address _stabilityAddress,
        string memory _baseUri
    )
        EditionAbstract(
            "Genius Collectibles",
            "GENFT-001",
            "1",
            _baseUri
        )
    {
        if (_geniAddress == address(0) ||
            _genftAddress == address(0) ||
            _stabilityAddress == address(0)) {
            revert ErrorNullAddress();
        }
        genftAddress = _genftAddress;
        geniAddress = _geniAddress;
        stabilityAddress = _stabilityAddress;
        geniContract = IGenius(_geniAddress);
        stabilityContract = IStability(_stabilityAddress);

        _setTokenURI(
            BOOSTER_TOKEN_ID,
            "booster.json"
        );

        _setTokenURI(
            ULTIMATE_TOKEN_ID,
            "ultimate.json"
        );

        _setURIs();
    }

    /**
     * @dev check oaGrantor permission
     */
    modifier onlyOaGrantor() {
        if (msg.sender != geniContract.oaGrantor()) {
            revert ErrorNotAllowed();
        }
        _;
    }

    /**
     * @dev check mint settings permission
     */
    modifier paymentTokenAcceptable(address colToken) {
        if (settingConfigured[colToken] == false ) {
            revert ErrorNonMintSetting();
        }
        _;
    }

    /**
     * @dev check if the edition is expired
     */
    modifier notEditionExpired() {
        if (expired > 0) {
            revert ErrorEditionExpired();
        }
        _;
    }

    /**
     * @dev adds a contractURI overrided method to ERC1155 contract that
     * returns a URL for the storefront-level metadata for the edition contract.
     */
    function contractURI() external pure override returns (string memory) {
        // TODO: $PRODUCTION_CID must be replaced before launching this contract.
        // set $PRODUCTION_CID to the location of the NFT creative visual assets
        return "ipfs://$PRODUCTION_CID/storefront.json";
    }

    /**
     * @dev set metadata for all NFTs, private function
     */
    function _setURIs() private {
        for (uint8 rarity = 0; rarity < 8; rarity++) {
            for (uint256 variety = 0; variety < VARIETIES[rarity]; variety++) {
                _setTokenURI(
                    // token id
                    ((uint256(rarity) << 8) | variety)
                    ,
                    // metadata
                    string(
                        abi.encodePacked(
                            Strings.toString(rarity),
                            "_",
                            Strings.toString(variety),
                            ".json"
                        )
                    )
                );
            }
        }
    }

    /**
     * @dev the number of edition version
     * @return version
     */
    function editionVersion() public pure override returns (uint256) {
        return 1;
    }

    /**
     * @notice mint ERC1155 token
     * @dev virtual function, should be overriden in the implementation contract
     * should be called only by Gnft contract
     * @param to receiver of the token
     * @param quantity of the token
     * @param rarityRand random for rarity
     * @param varietyRand random for variety
     */
    function mint(
        address to,
        uint256 quantity,
        uint256 rarityRand,
        uint256 varietyRand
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
            revert ErrorNotAllowed();
        }
        (uint256 tokenId, uint8 rarity, uint8 variety) = _genTokenId(
            rarityRand,
            varietyRand
        );
        tokenToRarity[tokenId] = rarity;
        tokenToVariety[tokenId] = variety;
        _mint(to, tokenId, quantity, "0x00");
        // NOTE: The examples below show how uri will be generated for opeansea compatability.
        // URI Example 1 : "ipfs://JGkARStQ5yBXgyfG2ZH3Jby8w6BgQmTRCQF5TrfB2hPjrD/Reserved.json"
        // URI Example 2 : "ipfs://JGkARStQ5yBXgyfG2ZH3Jby8w6BgQmTRCQF5TrfB2hPjrD/0_1.json"
        emit Mint(to, tokenId, quantity, rarity, variety);
        return (tokenId, rarity, variety);
    }

    /**
     * @notice generates token id from rx and ry
     * @dev private function
     * @param rand1 random for rarity
     * @param rand2 random for variety
     * @return token id must be a number > 0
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
        uint8 rarity; // if this is private...is it better on gas? ;x
        if (rand1 < MAX_MYTHIC_AMPED) {
            rarity = RARITY_MYTHIC_AMPED;
        } else if (rand1 < MAX_MYTHIC) {
            rarity = RARITY_MYTHIC;
        } else if (rand1 < MAX_RARE_AMPED) {
            rarity = RARITY_RARE_AMPED;
        } else if (rand1 < MAX_RARE) {
            rarity = RARITY_RARE;
        } else if (rand1 < MAX_UNCOMMON_AMPED) {
            rarity = RARITY_UNCOMMON_AMPED;
        } else if (rand1 < MAX_COMMON_AMPED) {
            rarity = RARITY_COMMON_AMPED;
        } else if (rand1 < MAX_UNCOMMON) {
            rarity = RARITY_UNCOMMON;
        } else {
            rarity = RARITY_COMMON;
        }

        // STEP 2: determine which variety of the rarity card will be selected.
        uint8 variety = uint8(rand2 % VARIETIES[rarity]);

        // STEP 3: calculate the TokenId. It can't be zero
        uint256 tokenId = ((uint256(rarity) << 8) | variety) + 1;
        return (tokenId, rarity, variety);
    }

    /**
     * @notice generates token id for unpacking BOOSTER token from rx and ry
     * @dev private function
     * @param rand1 random for rarity
     * @param rand2 random for variety
     * @param cardIndex booster card index
     * @return token id must be a number > 0
     */
    function _genTokenIdForBoosterUnpack(uint256 rand1, uint256 rand2, uint256 cardIndex)
        private
        view
        returns (
            uint256,
            uint8,
            uint8
        )
    {
        uint8 rarity;
        if (cardIndex == 0) {
            rarity = RARITY_COMMON;
        } else if (cardIndex == 1) {
            
        } else if (cardIndex == 2) {
            
        } else if (cardIndex == 3) {
            
        }

        // STEP 2: determine which variety of the rarity card will be selected.
        uint8 variety = uint8(rand2 % VARIETIES[rarity]);

        // STEP 3: calculate the TokenId. It can't be zero
        uint256 tokenId = ((uint256(rarity) << 8) | variety) + 1;
        return (tokenId, rarity, variety);
    }

    /**
     * @notice generates token id for unpacking ULTIMATE token from rx and ry
     * @dev private function
     * @param rand1 random for rarity
     * @param rand2 random for variety
     * @param cardIndex ultimate card index
     * @return token id must be a number > 0
     */
    function _genTokenIdForUltimateUnpack(uint256 rand1, uint256 rand2, uint256 cardIndex)
        private
        view
        returns (
            uint256,
            uint8,
            uint8
        )
    {
        uint8 rarity;
        if (cardIndex < 4) {
            rarity = RARITY_COMMON;
        } else if (cardIndex < 9) {
            
        } else if (cardIndex < 11) {
            
        } else if (cardIndex < 14) {
            
        } else if (cardIndex == 14) {
            
        } else if (cardIndex == 15) {
            
        }

        // STEP 2: determine which variety of the rarity card will be selected.
        uint8 variety = uint8(rand2 % VARIETIES[rarity]);

        // STEP 3: calculate the TokenId. It can't be zero
        uint256 tokenId = ((uint256(rarity) << 8) | variety) + 1;
        return (tokenId, rarity, variety);
    }


    /**
     * @notice burn token
     * @dev burn tokn
     * @param from account
     * @param tokenId token id
     * @param amount amount
     */
    function burn(
        address from,
        uint256 tokenId,
        uint256 amount
    ) external {
        _burn(from, tokenId, amount);
    }

    /**
     * @notice define user mint setting
     * @dev called only by oaGrantor
        @param colToken payment token
        @param amount1 collateral amount cost to mint 1 “ULTIMATE PACK” NFT
        @param amount2 collateral amount cost to mint 1 "BOOSTER PACK" NFT
     */
    function defineUserMints(
        address colToken,
        uint256 amount1,
        uint256 amount2
    ) external onlyOaGrantor {
        // checking existingCollaterals, activeCollaterals
        if (
            !stabilityContract.existingCollaterals(colToken) ||
            !stabilityContract.activeCollaterals(colToken)
           ) {
            revert ErrorInvalidCollateral();
        }

        MintSetting memory setting = MintSetting({
            //NOTE colToken can be removed as long as it's used in mapping key
            paymentToken: colToken,
            feeForUltimate: amount1,
            feeForBooster: amount2
        });
        mintSettings[colToken] = setting;
        listMintCollaterals.push(setting);
        settingConfigured[colToken] = true;
    }

    /**
     * @dev remove mint setting for the payment token, called by only oaGrantor
     * @param paymentToken token address to be removed
     */
    function removeUserMint(address paymentToken) external
        onlyOaGrantor
        paymentTokenAcceptable(paymentToken)
    {
        delete mintSettings[paymentToken];
        delete settingConfigured[paymentToken];
        // load storage variable to memory for txn gas optimization
        MintSetting[] memory list = listMintCollaterals;
        for (uint256 i = 0; i < list.length; i++) {
            if (list[i].paymentToken != paymentToken) continue;
            // apply the gas opt algo for array
            listMintCollaterals[i] = list[list.length - 1];
            listMintCollaterals.pop();
            break;
        }
    }

    /**
     * @dev mint "ULTIMATE PACK" NFT with quantity
     * @param paymentToken token address for payout
     * @param quantity amount of token
     */
    function userMintUltimate(address paymentToken, uint256 quantity) external
        notEditionExpired
        paymentTokenAcceptable(paymentToken)
        payable {
        MintSetting memory setting = mintSettings[paymentToken];
        //NOTE: start payment procedure
        uint256 totalFee = setting.feeForUltimate * quantity;

        if (paymentToken == address(0)) {
            // native token payment
            if (msg.value < totalFee) {
                revert ErrorInsufficientDeposit();
            }
            (bool success, ) = payable(stabilityAddress).call{value: msg.value}("");
            if (!success) {
                revert ErrorUnknown();
            }
        } else if (paymentToken == geniAddress) {
            // GENI ERC20 token payment
            IERC20(paymentToken).safeTransferFrom(msg.sender, geniContract.oaBeneficiary(),
                totalFee);
        } else {
            // other ERC20 token payment
            IERC20(paymentToken).safeTransferFrom(msg.sender, stabilityAddress,
                totalFee);
        }
        // end payment procedure

        // NOTE: start minting tokens
        _mint(msg.sender, ULTIMATE_TOKEN_ID, quantity, "0x00");
        emit MintUltimatePacks(msg.sender, ULTIMATE_TOKEN_ID, quantity);

    }

    /**
     * @dev  allows the user to unpack multiple ULTIMATE PACKS at once
     * @param quantity the amount for unpacking
     */
    function unpackUltimate(uint256 quantity)
        external {
        if (oneUnpackPerBlock[msg.sender][block.number]) {
            revert MustWaitAnotherBlock();
        }
        oneUnpackPerBlock[msg.sender][block.number] = true;

        //_burn will be reverted if he has sufficient quantity.
        // no need to catch it up
        _burn(msg.sender, ULTIMATE_TOKEN_ID, quantity);

        uint256[] memory tokens = new uint256[](ULTIMATE_YIELD * quantity);
        uint8[] memory rarities = new uint8[](ULTIMATE_YIELD * quantity);
        uint8[] memory varieties = new uint8[](ULTIMATE_YIELD * quantity);
        for (uint256 i = 0; i < quantity; i++) {
            for (uint256 j = 0; j < ULTIMATE_YIELD; j++) {
                uint256 rRand = _random(msg.sender, 400999 + (i * quantity * ULTIMATE_YIELD + j));
                uint256 vRand = _random(msg.sender, 400999 + (i * quantity * ULTIMATE_YIELD + j + ULTIMATE_YIELD));
                (uint256 tokenId, uint8 rarity, uint8 variety) = _genTokenIdForUltimateUnpack(rRand, vRand, j);
                if (tokenId == 0) continue;
                _mint(msg.sender, tokenId, 1, "0x00");
                tokens[i * ULTIMATE_YIELD + j] = tokenId;
                rarities[i * ULTIMATE_YIELD + j] = rarity;
                varieties[i * ULTIMATE_YIELD + j] = variety;
            }
        }
        emit UnpackUltimate(msg.sender, quantity, tokens, rarities, varieties);
    }

    /**
     * @dev mint "BOOSTER PACK" NFT with quantity
     * @param paymentToken token address for payout
     * @param quantity amount of token
     */
    function userMintBooster(address paymentToken, uint256 quantity) external
        notEditionExpired
        paymentTokenAcceptable(paymentToken)
        payable {
        MintSetting memory setting = mintSettings[paymentToken];
        //NOTE: start payment procedure
        uint256 totalFee = setting.feeForBooster * quantity;
        if (paymentToken == address(0)) {
            // native token payment
            if (msg.value < totalFee) {
                revert ErrorInsufficientDeposit();
            }
            (bool success, ) = payable(stabilityAddress).call{value: msg.value}("");
            if (!success) {
                revert ErrorUnknown();
            }
        } else if (paymentToken == geniAddress) {
            // GENI ERC20 token payment
            IERC20(paymentToken).safeTransferFrom(msg.sender, geniContract.oaBeneficiary(),
                totalFee);
        } else {
            // other ERC20 token payment
            IERC20(paymentToken).safeTransferFrom(msg.sender, stabilityAddress,
                totalFee);
        }
        // end payment procedure

        // NOTE: start minting tokens
        _mint(msg.sender, BOOSTER_TOKEN_ID, quantity, "0x00");
        emit MintBoosterPacks(msg.sender, BOOSTER_TOKEN_ID, quantity);
    }

    /**
     * @dev  allows the user to unpack multiple BOOSTER PACKS at once
     * @param quantity the amount for unpacking
     */
    function unpackBooster(uint256 quantity)
        external {
        if (oneUnpackPerBlock[msg.sender][block.number]) {
            revert MustWaitAnotherBlock();
        }
        oneUnpackPerBlock[msg.sender][block.number] = true;

        //_burn will be reverted if he has sufficient quantity.
        // no need to catch it up
        _burn(msg.sender, BOOSTER_TOKEN_ID, quantity);
        // mint token id 0 with 4 quantity
        uint256[] memory tokens = new uint256[](BOOSTER_YIELD * quantity);
        uint8[] memory rarities = new uint8[](BOOSTER_YIELD * quantity);
        uint8[] memory varieties = new uint8[](BOOSTER_YIELD * quantity);
        for (uint256 i = 0; i < quantity; i++) {
            for (uint256 j = 0; j < BOOSTER_YIELD; j++) {
                uint256 rRand = _random(msg.sender, 5500999 + (i * quantity * BOOSTER_YIELD + j));
                uint256 vRand = _random(msg.sender, 5500999 + (i * quantity * BOOSTER_YIELD + j + BOOSTER_YIELD));
                (uint256 tokenId, uint8 rarity, uint8 variety) = _genTokenIdForBoosterUnpack(rRand, vRand, j);
                if (tokenId == 0) continue;
                _mint(msg.sender, tokenId, 1, "0x00");
                tokens[i * BOOSTER_YIELD + j] = tokenId;
                rarities[i * BOOSTER_YIELD + j] = rarity;
                varieties[i * BOOSTER_YIELD + j] = variety;
            }
        }
        emit UnpackBooster(msg.sender, quantity, tokens, rarities, varieties);
    }
}

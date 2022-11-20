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
    event UserMint(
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
    uint256 public constant MAX_MYTHIC_FOIL = PHI_NPOW_11;
    uint256 public constant MAX_MYTHIC = MAX_MYTHIC_FOIL + PHI_NPOW_10;
    uint256 public constant MAX_RARE_FOIL = MAX_MYTHIC + PHI_NPOW_10;
    uint256 public constant MAX_RARE = MAX_RARE_FOIL + PHI_NPOW_7;
    uint256 public constant MAX_UNCOMMON_FOIL = MAX_RARE + PHI_NPOW_7;
    uint256 public constant MAX_COMMON_FOIL = MAX_UNCOMMON_FOIL + PHI_NPOW_6;
    uint256 public constant MAX_UNCOMMON = MAX_COMMON_FOIL + PHI_NPOW_3;

    // Rarities: maximum of 256 different rarities (8 bits)
    uint8 private constant RARITY_COMMON = 0;
    uint8 private constant RARITY_UNCOMMON = 1;
    uint8 private constant RARITY_COMMON_FOIL = 2;
    uint8 private constant RARITY_UNCOMMON_FOIL = 3;
    uint8 private constant RARITY_RARE = 4;
    uint8 private constant RARITY_RARE_FOIL = 5;
    uint8 private constant RARITY_MYTHIC = 6;
    uint8 private constant RARITY_MYTHIC_FOIL = 7;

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
     feeForSingle: collateral amount cost to mint 1 NFT of a certain rarity and variety
     */
    struct MintSetting {
        address paymentToken;
        uint256 feeForUltimate;
        uint256 feeForBooster;
        uint256 feeForSingle;
    }

    mapping(address => MintSetting) public mintSettings;
    mapping(address => bool) public settingConfigured;
    MintSetting[] public listMintCollaterals;

    constructor(
        address _geniAddress,
        address _gnftAddress,
        address _stabilityAddress,
        string memory _baseUri
    )
        EditionAbstract(
            "Genius NFT Edition 001-2022q4",
            "GNFT-001",
            "1",
            _baseUri
        )
    {
        if (_geniAddress == address(0) ||
            _gnftAddress == address(0) ||
            _stabilityAddress == address(0)) {
            revert ErrorNullAddress();
        }
        gnftAddress = _gnftAddress;
        geniAddress = _geniAddress;
        stabilityAddress = _stabilityAddress;
        geniContract = IGenius(_geniAddress);
        stabilityContract = IStability(_stabilityAddress);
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
        require(msg.sender == gnftAddress, "u");
        // determine token id
        mintCount += quantity;
        (uint256 tokenId, uint8 rarity, uint8 variety) = _genTokenId(
            rarityRand,
            varietyRand
        );
        cardCount[rarity][variety] += quantity;
        tokenToRarity[tokenId] = rarity;
        tokenToVariety[tokenId] = variety;
        tokenIds.push(tokenId);
        usedTokenId[tokenId] = true;
        _mint(to, tokenId, quantity, "0x00");

        // rule to generate ipfs file name from rarity and quantity;
        // NOTE: 1_1.json
        string memory ipfsFilename = string(
            abi.encodePacked(
                Strings.toString(rarity),
                "_",
                Strings.toString(variety),
                ".json"
            )
        );

        _setURI(tokenId, ipfsFilename);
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
     * @return token id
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
        if (rand1 < MAX_MYTHIC_FOIL) {
            rarity = RARITY_MYTHIC_FOIL;
        } else if (rand1 < MAX_MYTHIC) {
            rarity = RARITY_MYTHIC;
        } else if (rand1 < MAX_RARE_FOIL) {
            rarity = RARITY_RARE_FOIL;
        } else if (rand1 < MAX_RARE) {
            rarity = RARITY_RARE;
        } else if (rand1 < MAX_UNCOMMON_FOIL) {
            rarity = RARITY_UNCOMMON_FOIL;
        } else if (rand1 < MAX_COMMON_FOIL) {
            rarity = RARITY_COMMON_FOIL;
        } else if (rand1 < MAX_UNCOMMON) {
            rarity = RARITY_UNCOMMON;
        } else {
            rarity = RARITY_COMMON;
        }

        // STEP 2: determine which variety of the rarity card will be selected.
        uint8 variety = uint8(rand2 % VARIETIES[rarity]);

        // STEP 3: calculate the Token ID.
        //
        // NOTE: this is a 64-bit number
        // * Timestamp of mint :) [127-64]
        // * Reserved (for future, or for sequence overflow) 14:[63-50]
        // * Sequence 24:[49-26]
        // * Edition 10:[25-16]
        // * Rarity 8:[15-8]
        // * Variety 8:[7-0]
        //
        // 64? timestamp of creation? :D
        // 10, 8, 8, 14, 24
        uint256 tokenId = ((uint256(rarity) << 8) | variety);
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
        @param amount2 collateral amount cost to mint 1 NFT of a certain rarity and variety
        @param amount3 collateral amount cost to mint 1 NFT of a certain rarity and variety
     */
    function defineUserMints(
        address colToken,
        uint256 amount1,
        uint256 amount2,
        uint256 amount3
    ) external onlyOaGrantor {
        // checking existingCollaterals, activeCollaterals
        if (
            stabilityContract.existingCollaterals(colToken) == false ||
            stabilityContract.activeCollaterals(colToken) == false
           ) {
            revert ErrorInvalidCollateral();
        }

        MintSetting memory setting = MintSetting({
            //NOTE colToken can be removed as long as it's used in mapping key
            paymentToken: colToken,
            feeForUltimate: amount1,
            feeForBooster: amount2,
            feeForSingle: amount3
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
        paymentTokenAcceptable(paymentToken) payable {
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
        string memory ipfsFilename = string(abi.encodePacked(
            "ultimate.json")
        );
        _setURI(ULTIMATE_TOKEN_ID, ipfsFilename);
        emit MintUltimatePacks(msg.sender, ULTIMATE_TOKEN_ID, quantity);

    }

    /**
     * @dev  allows the user to unpack multiple ULTIMATE PACKS at once
     * @param quantity the amount for unpacking
     */
    function unpackUltimate(uint256 quantity)
        external {
        //_burn will be reverted if he has sufficient quantity.
        // no need to catch it up
        _burn(msg.sender, ULTIMATE_TOKEN_ID, quantity);
        // mint token id 0 with 4 quantity
        uint256[] memory tokens = new uint256[](ULTIMATE_YIELD * quantity);
        uint8[] memory rarities = new uint8[](ULTIMATE_YIELD * quantity);
        uint8[] memory varieties = new uint8[](ULTIMATE_YIELD * quantity);
        for (uint256 i = 0; i < quantity; i++) {
            for (uint256 j = 0; j < ULTIMATE_YIELD; j++) {
                uint256 rRand = _random(400999 + (i * quantity * ULTIMATE_YIELD + j));
                uint256 vRand = _random(400999 + (i * quantity * ULTIMATE_YIELD + j + ULTIMATE_YIELD));
                (uint256 tokenId, uint8 rarity, uint8 variety) = _genTokenId(rRand, vRand);
                _mint(msg.sender, tokenId, 1, "0x00");
                tokens[i * ULTIMATE_YIELD + j] = tokenId;
                rarities[i * ULTIMATE_YIELD + j] = rarity;
                varieties[i * ULTIMATE_YIELD + j] = variety;
                
                string memory ipfsFilename = string(
                    abi.encodePacked(
                        Strings.toString(rarity),
                        "_",
                        Strings.toString(variety),
                        ".json"
                    )
                );
                _setURI(tokenId, ipfsFilename);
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
        paymentTokenAcceptable(paymentToken) payable {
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
        string memory ipfsFilename = string(abi.encodePacked(
            "booster.json")
        );
        _setURI(BOOSTER_TOKEN_ID, ipfsFilename);
        emit MintBoosterPacks(msg.sender, BOOSTER_TOKEN_ID, quantity);
    }

    /**
     * @dev  allows the user to unpack multiple BOOSTER PACKS at once
     * @param quantity the amount for unpacking
     */
    function unpackBooster(uint256 quantity)
        external {
        //_burn will be reverted if he has sufficient quantity.
        // no need to catch it up
        _burn(msg.sender, BOOSTER_TOKEN_ID, quantity);
        // mint token id 0 with 4 quantity
        uint256[] memory tokens = new uint256[](BOOSTER_YIELD * quantity);
        uint8[] memory rarities = new uint8[](BOOSTER_YIELD * quantity);
        uint8[] memory varieties = new uint8[](BOOSTER_YIELD * quantity);
        for (uint256 i = 0; i < quantity; i++) {
            for (uint256 j = 0; j < BOOSTER_YIELD; j++) {
                uint256 rRand = _random(5500999 + (i * quantity * BOOSTER_YIELD + j));
                uint256 vRand = _random(5500999 + (i * quantity * BOOSTER_YIELD + j + BOOSTER_YIELD));
                (uint256 tokenId, uint8 rarity, uint8 variety) = _genTokenId(rRand, vRand);
                _mint(msg.sender, tokenId, 1, "0x00");
                tokens[i * BOOSTER_YIELD + j] = tokenId;
                rarities[i * BOOSTER_YIELD + j] = rarity;
                varieties[i * BOOSTER_YIELD + j] = variety;
                string memory ipfsFilename = string(
                    abi.encodePacked(
                        Strings.toString(rarity),
                        "_",
                        Strings.toString(variety),
                        ".json"
                    )
                );
                _setURI(tokenId, ipfsFilename);
                
            }
        }
        emit UnpackBooster(msg.sender, quantity, tokens, rarities, varieties);
    }

    /**
     * @dev mint the other NFT with quantity
     * @param paymentToken token address for payout
     * @param quantity amount of token
     */
    function userMint(address paymentToken, uint256 quantity) external
        paymentTokenAcceptable(paymentToken) payable {
        MintSetting memory setting = mintSettings[paymentToken];
        //NOTE: start payment procedure
        uint256 totalFee = setting.feeForSingle * quantity;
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
        // start mint NFTs
        uint256[] memory tokens = new uint256[](quantity);
        uint8[] memory rarities = new uint8[](quantity);
        uint8[] memory varieties = new uint8[](quantity);
        for(uint256 i = 0; i < quantity; i++) {
            uint256 rRand = _random(600999 + (quantity + i));
            uint256 vRand = _random(600999 + (quantity + i + 1));
            (uint256 tokenId, uint8 rarity, uint8 variety) = _genTokenId(rRand, vRand);
            _mint(msg.sender, tokenId, 1, "0x00");
            tokens[i] = tokenId;
            rarities[i] = rarity;
            varieties[i] = variety;
            string memory ipfsFilename = string(
                abi.encodePacked(
                    Strings.toString(rarity),
                    "_",
                    Strings.toString(variety),
                    ".json"
                )
            );
            _setURI(tokenId, ipfsFilename);
        }
        emit UserMint(msg.sender, quantity, tokens, rarities, varieties);
    }

    /**
     * @dev    Calculates a secure-ish random 256-bit number.
     * @param  _salt  when multiple random numbers are necessary, this is used
     *                to add some randomness.  This is important because within
     *                a single transaction, the random number will be exactly
     *                the same without this _salt.
     */
    function _random(uint256 _salt) internal view returns (uint256) {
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
}

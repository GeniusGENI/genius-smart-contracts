// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "./EditionAbstract.sol";

contract Edition001 is EditionAbstract {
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
    // everything else is considered a COMMON.
    // PHI_PRECISION
    uint256 public constant MAX_COMMON = 10**27;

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
    uint8[] public VARIETIES = [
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

    mapping(uint256 => uint8) public tokenIdToCoordX;
    mapping(uint256 => uint8) public tokenIdToCoordY;
    mapping(uint256 => bool) public usedTokenId;

    // total amount minted
    uint256 mintCount;
    string public baseURI;
    constructor(address _gnftAddress, string memory _baseURI)
        EditionAbstract("Genius NFT Edition 001-2022q4", "GNFT-001", "1")
    {
        require(_gnftAddress != address(0), "u");
        gnftAddress = _gnftAddress;

        // NOTE: baseURI format is as following:
        // Format: "ipfs://CID/"
        // Example: "ipfs://JGkARStQ5yBXgyfG2ZH3Jby8w6BgQmTRCQF5TrfB2hPjrD/"
        _setBaseURI(_baseURI);
        baseURI = _baseURI;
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
     * @param rx X-coordination random number
     * @param ry Y-coordination random number
     */
    function mint(
        address to,
        uint256 quantity,
        uint256 rx,
        uint256 ry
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
        (uint256 tokenId, uint8 rarity, uint8 variety) = _genTokenId(rx, ry);
        tokenIdToCoordX[tokenId] = rarity;
        tokenIdToCoordY[tokenId] = variety;
        tokenIds.push(tokenId);
        usedTokenId[tokenId] = true;
        mintCount += quantity;
        _mint(to, tokenId, quantity, "0x00");

        // rule to generate ipfs file name from rarity and quantity;
        // NOTE: 1_1.json
        string memory ipfsFilename;
        if (rarity == 0 && variety == 0) {
            ipfsFilename = string(abi.encodePacked("Reserved.json"));
        } else {
            ipfsFilename = string(
                abi.encodePacked(
                    Strings.toString(rarity),
                    "_",
                    Strings.toString(variety),
                    ".json"
                )
            );
        }

        _setURI(tokenId, ipfsFilename);
        // NOTE: The examples below show how uri will be generated for opeansea compatability.
        // URI Example 1 : "ipfs://JGkARStQ5yBXgyfG2ZH3Jby8w6BgQmTRCQF5TrfB2hPjrD/Reserved.json"
        // URI Example 2 : "ipfs://JGkARStQ5yBXgyfG2ZH3Jby8w6BgQmTRCQF5TrfB2hPjrD/0_1.json"
        return (tokenId, rarity, variety);
    }

    /**
     * @notice generates token id from rx and ry
     * @dev private function
     * @param rand1 x-coordination
     * @param rand2 y-coordination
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
        uint256 tokenId = (// 14 bits are reserved for the future
        //            (block.timestamp << 64) |
        //            (reserved << 24) |
        (mintCount << 26) |
            (editionVersion() << 16) |
            (uint256(rarity) << 8) |
            variety);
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
     * @dev adds a contractURI method to ERC1155 contract that
     * returns a URL for the storefront-level metadata for the edition contract.
     */
    function contractURI() public view returns (string memory) {
        return string(abi.encodePacked(baseURI, "metadata.json"));
    }

    /**
     * @notice update base uri
     * @dev called by owner, changing new CID on IPFS
     * @param _baseURI base uri in the format: ipfs://CID/
     */
    function setBaseURI(string memory _baseURI) external onlyOwner {
        _setBaseURI(_baseURI);
        baseURI = _baseURI;
    }
}

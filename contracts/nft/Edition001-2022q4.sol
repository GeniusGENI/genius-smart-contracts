// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "./EditionAbstract.sol";

contract Edition001 is EditionAbstract {

    uint10 public constant EDITION = 1;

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
    uint256 private constant RARITY_COMMON = 0;
    uint256 private constant RARITY_UNCOMMON = 1;
    uint256 private constant RARITY_COMMON_FOIL = 2;
    uint256 private constant RARITY_UNCOMMON_FOIL = 3;
    uint256 private constant RARITY_RARE = 4;
    uint256 private constant RARITY_RARE_FOIL = 5;
    uint256 private constant RARITY_MYTHIC = 6;
    uint256 private constant RARITY_MYTHIC_FOIL = 7;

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
    ]

    // TODO: we need a constant for this (in the abstract?)
    // the NFT Asset Sequence ("count") cannot be a value greater than
    // 2^24 - 1.  So what happens if we mint beyond this number?  then
    // just keep the max number :) therefore, many people could have
    // the "maximum token ID", right?
    //
    // offset of the card is:
    // cardCount[tokenId] = count;
    // or...
    // cardCount[rarity * maxVariety + variety] = count;
    mapping(uint256 => uint256) public cardCount;

    constructor()
        EditionAbstract("Genius NFT Edition 001-2022q4", "GNFT-001", "1")
    {}

    function editionNumber() external view {
        return 1;
    }

    function mint(address to, uint256 tokenId) public override onlyOwner {
        super.mint(to, tokenId);
        _safeMint(to, tokenId);
    }

    function mintNft(address _recipient, uint256 rand1, uint256 rand2) external {
        // TODO: how can we require that EVERY Edition from EditionAbstract can
        // only have the mintNft function called by the GNFT Controller?
        // STEP 1: determine the rarity based on random number 1.
        uint256 rarity; // if this is private...is it better on gas? ;x
        if (rand1 < MAX_MYTHIC_FOIL) {
            rarity = RARITY_MYTHIC_FOIL;
        }
        else if (rand1 < MAX_MYTHIC) {
            rarity = RARITY_MYTHIC;
        }
        else if (rand1 < MAX_RARE_FOIL) {
            rarity = RARITY_RARE_FOIL;
        }
        else if (rand1 < MAX_RARE) {
            rarity = RARITY_RARE;
        }
        else if (rand1 < MAX_UNCOMMON_FOIL) {
            rarity = RARITY_UNCOMMON_FOIL;
        }
        else if (rand1 < MAX_COMMON_FOIL) {
            rarity = RARITY_COMMON_FOIL;
        }
        else if (rand1 < MAX_UNCOMMON) {
            rarity = RARITY_UNCOMMON;
        }
        else {
            rarity = RARITY_COMMON;
        }

        // STEP 2: determine which variety of the rarity card will be selected.
        uint8 variety = rand2 % VARIETIES[rarity];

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
        sequence = 0;       // replace this with the card mint counter.
        uint256 tokenId = (
            // 14 bits are reserved for the future
//            (block.timestamp << 64) |
//            (reserved << 24) |
            (sequence << 26) |
            (EDITION << 16) |
            (rarity << 8) |
            variety
        );

        // STEP 4: maintenance
        // TODO:
//        cardCount[rarity][variety]++;

        // FINALLY: mint 1 of these NFTs for the recipient.
        // Note: remove the 'sequence' from the tokenId
        mint(_recipient, tokenId);
        // are we able to save a "unique" ID that contains the sequence,
        // reserved, and timestamp? =X

        // emit extra information for the event...
//        emit GeniusNftMinted(_recipient, address(this), tokenId, ipfsImage,
//            ipfsMetadata, rarity);
    }

}

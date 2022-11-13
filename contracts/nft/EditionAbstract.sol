// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/utils/cryptography/draft-EIP712.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

abstract contract EditionAbstract is EIP712, ERC721URIStorage, Ownable {
    uint256 internal constant PHI_PRECISION = 10**27;
    uint256[] public tokenIds;

    constructor(
        string memory _name,
        string memory _symbol,
        string memory _version
    ) ERC721(_name, _symbol) EIP712(_name, _version) {}

    function mint(address to, uint256 tokenId) public virtual {
        tokenIds.push(tokenId);
    }

    function mintNft(address recipient, uint256 salt) external;

    // The following functions are overrides required by Solidity.

    function _afterTokenTransfer(
        address from,
        address to,
        uint256 tokenId
    ) internal override(ERC721) {
        super._afterTokenTransfer(from, to, tokenId);
    }

    function tokenURI(uint256 tokenId)
        public
        view
        override(ERC721URIStorage)
        returns (string memory)
    {
        return super.tokenURI(tokenId);
    }

    function _burn(uint256 tokenId) internal override(ERC721URIStorage) {
        super._burn(tokenId);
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

}

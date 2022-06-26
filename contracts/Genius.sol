pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

contract Genius is ERC20 {
    using SafeERC20 for ERC20;
    // Origin Address Wallet
    address originAccountPrivileged;
    address originAccount;
    // claim root
    bytes32 public immutable MERKLE_ROOT =
        0x48f3c2dcbb4a4b66ab53078ff0afbcfa62af1d2b097aa67c768e194d0d6ea184;
    // store of which addresses have claimed
    mapping(address => bool) public claimed;
    // GENIUS decimals
    uint256 public immutable DECIMALS = 9;
    // launch day timestamp
    uint256 public immutable LAUNCH_TIMESTAMP = 1656101540; // fri, jun 24th for now...

    // Miner Storage
    mapping(address => mapping(uint => Miner)) miners;
    // Miner Data Struct
    struct Miner {
        uint principle;
        uint promiseDays;
        uint promiseEndDay;
        uint rewardShares;
        uint shareRate;
        uint startDay;
        uint lemRewardsClaimed;
        uint forceShutdownDay;
        uint minerEndDay;
        //for Policy below, 0 == simple, false (default) == simple
        uint policy;
        bool underAuction;
    }

    event Claim(address indexed claimant, uint256 amount);
    event ClaimPost720(
        address indexed benefactor,
        address indexed claimant,
        uint256 amount
    );

    constructor(address _originAccountPrivileged, address _originAccount)
        ERC20("Genius", "GENI")
    {
        originAccountPrivileged = (_originAccountPrivileged);
        originAccount = (_originAccount);
        // premint for the claims
        _mint(address(this), 240000000000 * 10**decimals());
    }

    // Change current Oa address / Must be the current OA to run this function
    function changeOa(address _originAccount) public {
        originAccount = _originAccount;
    }

    // Change Oa Account / Grants OA_ROLE to run changeOa function
    function changeOaAccount(address _originAccountPrivileged) public {
        originAccountPrivileged = _originAccountPrivileged;
    }

    // Returns the Active Oa
    function activeOaAccountPrivileged() public view returns (address) {
        return originAccountPrivileged;
    }

    function activeOaAccount() public view returns (address) {
        return originAccount;
    }

    /**
     * @dev helper for the current day number since launch time
     * @return Current day number (zero-based)
     */
    function currentDay() external view returns (uint256) {
        return _currentDay();
    }

    function _currentDay() internal view returns (uint256) {
        return (block.timestamp - LAUNCH_TIMESTAMP) / 1 days;
    }

    /**
     * @dev Claims for initial GENI distribution
     * @param destination is the claimant, based on off chain data
     * @param amount claimant's amount of GENI to distribute
     * @param merkleLeaf hashed keypair of claimant data address: aount
     * @param merkleProof array of hashes up the merkleTree
     */
    function claimGenius(
        address destination,
        uint256 amount,
        string calldata merkleLeaf,
        bytes32[] calldata merkleProof
    ) external {
        require(
            canClaim(destination, merkleLeaf, merkleProof),
            "Invalid Claim"
        );

        claimed[destination] = true;

        if (_currentDay() <= 720 || destination == msg.sender) {
            ERC20(address(this)).safeTransfer(destination, amount);
            emit Claim(destination, amount);
            return;
        }
        // the 720 day mark has passed...
        // we transfer 100 GENI to the caller and the rest to the actual claimant

        ERC20(address(this)).safeTransfer(msg.sender, 100 * 10**DECIMALS);
        ERC20(address(this)).safeTransfer(
            destination,
            amount - (100 * 10**DECIMALS)
        );

        emit ClaimPost720(msg.sender, destination, amount);
    }

    /**
     * @dev helper for validating if an address has GENI to claim
     * @return true if claimant has not already claimed and the data is valid, false otherwise
     */
    function canClaim(
        address destination,
        string calldata merkleLeaf,
        bytes32[] calldata merkleProof
    ) public view returns (bool) {
        return
            !claimed[destination] &&
            MerkleProof.verify(
                merkleProof,
                MERKLE_ROOT,
                keccak256(abi.encodePacked(merkleLeaf))
            );
    }

    /**
     * @dev Summarize any prior individual day that has not already been summarized.
     * @return currentGeniusDay current Genius Day
     */
    function _summarizeDay() internal returns (currentGeniusDay) {}

    /**
     * @return rewardShares <define here>
     */
    function _calculateRewardShares(
        uint256 _geniPrinciple,
        uint256 _promiseDays
    ) internal returns (rewardShares) {
        /**
            reward shares = (geniusPrincipal + PromiseDaysBonus(_geniPrincipal, _promiseDays) + geniusSizeBonus(_geniPrincipal)) / SHARE_RATE_NEXT
         */
    }

    /**
     * @dev Initiates a new genius miner
     * @param _geniPrinciple amount of GENI allocated to this miner
     * @param _miningPolicy 0 = simple, 1 = advanced
     * @param _promiseDays amount of time pledged to mine
     */
    function newGeniusMiner(
        uint256 _geniPrinciple,
        uint8 _miningPolicy,
        uint256 _promiseDays
    ) public {
        require(
            _geniPrinciple > 0 &&
                _geniPrinciple <= ERC20(address(this)).balanceOf(msg.sender),
            "Not Enough GENI"
        );
        require(
            _promiseDays <= 4444 && _promiseDays > 0,
            "Max Promise Days Exceeded"
        );

        if (_miningPolicy == 1 && _promiseDays < 90)
            revert("Advanced Policy: Too Few Days");

        // this would be considered genius day 3
        // This is probably incorrect as far as the current day calculation; it's supposed to be the current genius day; I think.
        // more on this later.
        if (_currentDay() > 2) _summarizeDay();

        rewardShares = _calculateRewardShares();

        minerStore[msg.sender][minerStore[msg.sender].length] = Miner ({
                policy: _miningPolicy,
                

            }
        );

        policies = _miningPolicy;

        // If days promised is greater than 90 subtract the principle amount from the max supply & add principle amount to burnedSupply

        if (_promiseDays > 90) {
            _geniPrinciple - maxSupply;

            // Next genius day
            for (uint256 day = _promiseDays; day < _promiseDays; day++) {}

            burnedSupply.increment();

            minerStore;
        }
    }
}

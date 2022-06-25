pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

contract GeniusMock is ERC20 {
    using SafeERC20 for ERC20;
    // Origin Address Wallet
    address originAccountPrivileged;
    address originAccount;
    // claim root
    bytes32 public immutable MERKLE_ROOT =  0x48f3c2dcbb4a4b66ab53078ff0afbcfa62af1d2b097aa67c768e194d0d6ea184;
    // store of which addresses have claimed
    mapping(address => bool) public claimed;
    // GENIUS decimals
    uint256 public immutable DECIMALS = 9;
    // launch day timestamp
    uint256 public immutable LAUNCH_TIMESTAMP = 1656101540; // fri, jun 24th for now...

    event Claim(address indexed claimant, uint256 amount);
    event ClaimPost720(
        address indexed benefactor,
        address indexed claimant,
        uint256 amount
    );

    constructor(
        address _originAccountPrivileged,
        address _originAccount
    ) ERC20("Genius", "GENI") {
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
     * @dev PUBLIC FACING: External helper for the current day number since launch time
     * @return Current day number (zero-based)
     */
    function currentDay() external view returns (uint256) {
        return _currentDay();
    }

    function _currentDay() internal view returns (uint256) {
        return (block.timestamp - LAUNCH_TIMESTAMP) / 1 days;
    }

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

        ERC20(address(this)).safeTransfer(msg.sender, 100 * 10** DECIMALS);
        ERC20(address(this)).safeTransfer(
            destination,
            amount - (100 * 10** DECIMALS)
        );

        emit ClaimPost720(msg.sender, destination, amount);
    }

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
}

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
    bytes32 public immutable merkleRoot;
    // OA Role
    bytes32 public constant OA_ROLE = keccak256("OA_ROLE");
    // store of which addresses have claimed
    mapping(address => bool) public claimed;
    // genius launch time
    uint256 public launchDay;
    // contract owner
    address owner;

    event Claim(address indexed claimant, uint256 amount);
    event ClaimPost720(
        address indexed benefactor,
        address indexed claimant,
        uint256 amount
    );

    constructor(
        address _originAccountPrivileged,
        address _originAccount,
        bytes32 _merkleRoot
    ) ERC20("Genius", "GENI") {
        originAccountPrivileged = (_originAccountPrivileged);
        originAccount = (_originAccount);
        merkleRoot = _merkleRoot;
        owner = msg.sender;
        // premint for the claims
        _mint(address(this), 240000000000 * 10**decimals());
    }

    modifier onlyOwner() {
        require(msg.sender == owner);
        _;
    }

    // Change current Oa address / Must be the current OA to run this function
    function changeOa(address _originAccount) public onlyOwner {
        originAccount = _originAccount;
    }

    // Change Oa Account / Grants OA_ROLE to run changeOa function
    function changeOaAccount(address _originAccountPrivileged)
        public
        onlyOwner
    {
        originAccountPrivileged = _originAccountPrivileged;
    }

    // Returns the Active Oa
    function activeOaAccountPrivileged() public view returns (address) {
        return originAccountPrivileged;
    }

    function activeOaAccount() public view returns (address) {
        return originAccount;
    }

    function decimals() public view virtual override returns (uint8) {
        return 9;
    }

    function setLaunchDay(uint256 _day) public onlyOwner {
        launchDay = _day;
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
        // require(launchDay > 0, "Not Live");

        claimed[destination] = true;

        if (block.timestamp < launchDay + 720 days) {
            ERC20(address(this)).safeTransfer(destination, amount);
            emit Claim(destination, amount);
            return;
        }
        // the 720 day mark has passed...
        // we transfer 100 GENI to the caller and the rest to the actual claimant

        ERC20(address(this)).safeTransfer(msg.sender, 100 * 10**decimals());
        ERC20(address(this)).safeTransfer(
            destination,
            amount - (100 * 10**decimals())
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
                merkleRoot,
                keccak256(abi.encodePacked(merkleLeaf))
            );
    }
}

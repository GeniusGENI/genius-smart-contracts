// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import "../AssemblyERC20/AssemblyERC20.sol";

contract FakePhi is AssemblyERC20 {

    uint256 private number;
    uint256 internal constant WEIGHT_PRECISION = 10**12;

    struct StandardEdition {
        address editionAddress;
        uint56 id;
        uint40 startTime;
    }

    function PHI() public pure returns (uint) {
        return 12345;
    }

    function name() public view override returns (string memory) {
        return "FakePhi";
    }

    function symbol() public view override returns (string memory){
        return "FAKE";
    }

    function currentEdition() external view returns(StandardEdition memory oe) {
        address current = address(this);
        oe = StandardEdition({
            editionAddress: current,
            id: uint56(2),//VERSION,
            startTime: uint40(0)
        });
    }


    function burnBatch(
        address account,
        uint256[] memory ids,
        uint256[] memory amounts
    ) external {
        number +=1;
    }

    function burn(
        address account,
        uint256 genNft,
        uint256 unknownVar
    ) external {
        number +=1;
    }

    function expireOwnRefund() external {
        number +=1;
    }

    function claimRefund() external {
        number +=1;
    }

    function freeMint() external {
        _mint(msg.sender, 10**24);
    }

    function minerWeight(uint256 _amount) external returns (uint256) {
        return WEIGHT_PRECISION + 500;
    }

    function proofOfBenevolence(uint256 _amount, address _addy, uint256 _unknown, bool _unknownTwo) external returns (uint256) {
        return 1;
    }
}

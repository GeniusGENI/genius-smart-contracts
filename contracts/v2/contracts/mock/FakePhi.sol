// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import "../AssemblyERC20/AssemblyERC20.sol";

contract FakePhi is AssemblyERC20 {

    uint256 private number;
    uint256 internal constant WEIGHT_PRECISION = 10**12;
    address public edition;
    uint256 public phase;
    uint256 cgd;

    struct StandardEdition {
        address editionAddress;
        uint56 id;
        uint40 startTime;
    }


    struct Miner {
        // Slow 1: 256 bits
        bool policy;
        bool auctioned;
        bool exodus;
        uint16 startDay;
        uint16 promiseDays;
        uint16 lemClaimDay;
        uint88 rewardShares;
        uint96 penaltyDelta;

        // Slot 2: 208 bits
        uint8 transferFlags;
        uint40 ended;
        uint64 principal;
        uint96 debtIssueRate;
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

    function reserveSupply() public view returns (uint256){
        return this.totalSupply();
    }


    function getStabilityMetricsForRoyaltyReceiver(uint256 _rSupply, address _token) public
             view returns(uint256 localMaxSystemDebt, uint256 rate, uint256 totalIssuedGenitos, uint256 maxTxDebt){
        localMaxSystemDebt = 10;
        rate = 20;
        totalIssuedGenitos = 30;
        maxTxDebt = 40;
    }

    function currentEdition() external view returns(StandardEdition memory oe) {
        oe = StandardEdition({
            editionAddress: address(this),
            id: uint56(2),//VERSION,
            startTime: uint40(0)
        });
    }

    function setAddition(address _edition) external {
        edition = _edition;
    }

    function issueGeniusDebt(address _token, uint256 _balance, uint256 _unkown, bool _unknownTwo) external {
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
        number += 1;
    }

    function freeMint() external {
        _mint(msg.sender, 10**24);
    }

    function minerWeight(uint256 _principal) external returns (uint256) {
        return WEIGHT_PRECISION + 500;
    }

    function proofOfBenevolence(uint256 _amount, address _addy, uint256 _unknown, bool _unknownTwo) external returns (uint256) {
        return 1;
    }

    function minerStore(address _address, uint256 _nextMinerToEnd) external returns (Miner memory myMiner) {}


    function endMiner(uint256 _nextMinerToEnd, bool _unknownA, bool _unknownB) external {}

    function getCurrentGeniusDay() public view returns (uint256){
        return cgd;
    }

    function setCurrentGeniusDay(uint256 _cgd) public {
        cgd = _cgd;
    }


    function setPhase(uint256 _phase) public {
        phase = _phase;
    }

    function phase3() public view returns (bool){
        return phase==3;
    }

}

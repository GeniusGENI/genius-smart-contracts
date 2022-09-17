// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.

pragma solidity ^0.8.4;
import "./Utilities.sol";


interface ICalendar {
    function decreaseBurnedSupply(uint256 _amount) external;
    function increaseBurnedSupply(uint256 _amount) external;
}
interface IGenius {
    function reserveSupply() external view returns (uint256);
}

contract PenaltyCounter is Base {

    // For further information, these are also defined in Utilities.sol
    uint256 internal constant PHI = 1618033988749894848204586834;
    uint256 internal constant PHI_NPOW_1 = 618033988749894848204586834;
    uint256 internal constant PHI_NPOW_3 = 236067977499789696409173668;
    uint256 internal constant PHI_NPOW_5 = 90169943749474241022934171;
    uint256 internal constant PHI_PRECISION = 1000000000000000000000000000;

    uint256 public penaltyCounter;
    uint256 public advLockedSupply;
    uint256 public basicLockedSupply;
    mapping(uint256 => uint256) public minerPopulation;

    address public geniusAddress;
    address public calendarAddress;

    // Percentile Precision: 10 ** 2
    uint256 internal constant MINER_PERCENTILE_PRECISION = 100;

    // Penalty Counter Precision: 10 ** 12
    uint256 internal constant PENALTY_COUNTER_PRECISION = 1000000000000;

    /**
     * @dev compare two numbers and return greater one.
     * @param a number a
     * @param b number b
     * @return greater value
     */
    function _max(uint256 a, uint256 b) internal pure returns (uint256) {
        return a > b ? a : b;
    }    

    constructor(address _geniusAddress, address _calendarAddress) {
        geniusAddress = _geniusAddress;
        calendarAddress = _calendarAddress;
    }

    function setCalendarAddress(address _calendarAddress) public {
        calendarAddress = _calendarAddress;
    }

    function decreasePenaltyCounter() public  {
        require(msg.sender == calendarAddress, "u");
        penaltyCounter = (penaltyCounter * PHI_NPOW_1) / PHI_PRECISION;
    }

    function deltaPenaltyCounter(uint256 _genitoPrincipal) public view returns(uint256) {
        return _deltaPenaltyCounter(_genitoPrincipal);
    }

    function increasePenaltyCounter(uint256 _genitoPrincipal) public {
        _increasePenaltyCounter(_genitoPrincipal);
    }

    function _increasePenaltyCounter(uint256 _genitoPrincipal) internal {
        penaltyCounter += _deltaPenaltyCounter(_genitoPrincipal);
    }

    function _deltaPenaltyCounter(uint256 _genitoPrincipal) internal view returns(uint256) {
        uint256 percentile = getPercentile(_genitoPrincipal);
        return _calcPenaltyCounter(percentile);
    }

    function penaltyRedistribution(bool minerPolicy, uint256 principalPenalties, uint256 rewardPenalties) public 
            returns(uint256 oaReceival, uint256 redistributedPenalties){
        if (minerPolicy) {
            advLockedSupply -= principalPenalties;
        } else {
            basicLockedSupply -= principalPenalties;
        }
        ICalendar(calendarAddress).increaseBurnedSupply(principalPenalties);
        uint totalPenalties = principalPenalties + rewardPenalties;
        redistributedPenalties = totalPenalties * PHI_PRECISION / PHI;
        oaReceival = totalPenalties - redistributedPenalties 
            - totalPenalties * PHI_NPOW_3 / PHI_PRECISION;
        ICalendar(calendarAddress).decreaseBurnedSupply(oaReceival);
    }

    function getPercentile(uint256 _genitoPrincipal)
        public
        view
        returns (uint256){
        uint256 maxOrder = getMaxOrder();
        uint256 order = getMinerOrder(_genitoPrincipal);
        uint256 minerOrder;
        uint256 minerOrder2;
        minerOrder = order > 0 ? order - 1 : 0;
        if (10**order == _genitoPrincipal) {
            minerOrder2 = minerOrder;
        } else {
            minerOrder2 = minerOrder + 1;
        }
        uint256 underOrders;
        uint256 underOrders2;
        uint256 totalOrders;

        for (uint256 i = 0; i <= minerOrder; i++) {
            underOrders += minerPopulation[i];
        }
        underOrders2 = (minerOrder2 == minerOrder)
            ? underOrders
            : underOrders + minerPopulation[minerOrder2];
        for (uint256 j = 0; j <= maxOrder; j++) {
            totalOrders += minerPopulation[j];
        }

        if (totalOrders == 0) return 0;

        uint256 x = _genitoPrincipal;
        uint256 x1 = 10**minerOrder2;
        uint256 x2 = 10**(minerOrder2 + 1);
        uint256 y1 = totalOrders > 0 ? underOrders : 0;
        uint256 y2 = totalOrders > 0 ? underOrders2 : 0;

        uint256 percentile = minerOrder < minerOrder2
            ? (MINER_PERCENTILE_PRECISION *
                (y1 + ((x - x1) * (y2 - y1)) / (x2 - x1))) / totalOrders
            : (MINER_PERCENTILE_PRECISION * y1) / totalOrders;

        return percentile;
    }

    function _calcPenaltyCounter(uint256 per) internal pure returns (uint256) {
        uint256 x1;
        uint256 x2;
        uint256 y1;
        uint256 y2;
        if (0 <= per && per < 5) {
            x1 = 0;
            x2 = 5;
            y1 = 158436219;
            y2 = 911051194;
        } else if (5 <= per && per < 10) {
            x1 = 5;
            x2 = 10;
            y1 = 911051194;
            y2 = 5220125694;
        } else if (10 <= per && per < 15) {
            x1 = 10;
            x2 = 15;
            y1 = 5220125694;
            y2 = 29312230751;
        } else if (15 <= per && per < 20) {
            x1 = 15;
            x2 = 20;
            y1 = 29312230751;
            y2 = 148047198032;
        } else if (20 <= per && per < 25) {
            x1 = 20;
            x2 = 25;
            y1 = 148047198032;
            y2 = 500000000000;
        } else if (25 <= per && per < 30) {
            x1 = 25;
            x2 = 30;
            y1 = 500000000000;
            y2 = 851952801968;
        } else if (30 <= per && per < 35) {
            x1 = 30;
            x2 = 35;
            y1 = 851952801968;
            y2 = 970687769249;
        } else if (35 <= per && per < 40) {
            x1 = 35;
            x2 = 40;
            y1 = 970687769249;
            y2 = 994779874306;
        } else if (40 <= per && per < 45) {
            x1 = 40;
            x2 = 45;
            y1 = 994779874306;
            y2 = 999088948806;
        } else if (45 <= per && per < 50) {
            x1 = 45;
            x2 = 50;
            y1 = 999088948806;
            y2 = 1000000000000;
        } else if (50 <= per && per < 55) {
            x1 = 50;
            x2 = 55;
            y1 = 1000000000000;
            y2 = 1358357398351;
        } else if (55 <= per && per < 60) {
            x1 = 55;
            x2 = 60;
            y1 = 1358357398351;
            y2 = 1635148952387;
        } else if (60 <= per && per < 65) {
            x1 = 60;
            x2 = 65;
            y1 = 1635148952387;
            y2 = 1809301070202;
        } else if (65 <= per && per < 70) {
            x1 = 65;
            x2 = 70;
            y1 = 1809301070202;
            y2 = 1905148253645;
        } else if (70 <= per && per < 75) {
            x1 = 70;
            x2 = 75;
            y1 = 1905148253645;
            y2 = 1954045260180;
        } else if (75 <= per && per < 80) {
            x1 = 75;
            x2 = 80;
            y1 = 1954045260180;
            y2 = 1978026114739;
        } else if (80 <= per && per < 85) {
            x1 = 80;
            x2 = 85;
            y1 = 1978026114739;
            y2 = 1989559748613;
        } else if (85 <= per && per < 90) {
            x1 = 85;
            x2 = 90;
            y1 = 1989559748613;
            y2 = 1995054753687;
        } else if (90 <= per && per < 95) {
            x1 = 90;
            x2 = 95;
            y1 = 1995054753687;
            y2 = 1997660979470;
        } else if (95 <= per && per <= 100) {
            x1 = 95;
            x2 = 100;
            y1 = 1997660979470;
            y2 = 1998894442726;
        }
        uint256 ret = y1 + ((y2 - y1) / (x2 - x1)) * (per - x1);
        return ret;
    }


    function getMinerOrder(uint256 _genitoPrincipal)
        public
        view
        returns (uint256 order)
    {
        bool flag;
        uint256 maxOrder = getMaxOrder();

        for (uint256 i = 0; i <= maxOrder && !flag; i++) {
            if (_genitoPrincipal / (10**i) < 10) {
                flag = true;
                order = i;
            }
        }
    }


    function getMaxOrder() public view returns (uint256 maxOrder) {
        bool flag;
        uint256 _reserveSupply = IGenius(geniusAddress).reserveSupply();
        for (uint256 i = 0; !flag; i++) {
            if (_reserveSupply / (10**i) < 10) {
                flag = true;
                maxOrder = i;
            }
        }
    }

    function getMinerPopulation(uint256 _order) public view returns (uint256) {
        return minerPopulation[_order];
    }

    function penaltyMultiplier(uint256 minerPenaltyDelta) public view returns (uint256) {
        return _max(
            0,
            penaltyCounter - minerPenaltyDelta
        ) * PHI_NPOW_5
            / PHI_PRECISION + PENALTY_COUNTER_PRECISION;
    }

    function incMinerPopulation(uint256 _order) public {
        minerPopulation[_order]++;
    }

    function decMinerPopulation(uint256 _order) public {
        minerPopulation[_order]--;
    }

    function incBasicLockedSupply(uint256 _amount) public {
        basicLockedSupply += _amount;
    }

    function decBasicLockedSupply(uint256 _amount) public {
        basicLockedSupply -= _amount;
    }

    function incAdvLockedSupply(uint256 _amount) public {
        advLockedSupply += _amount;
    }

    function decAdvLockedSupply(uint256 _amount) public {
        advLockedSupply -= _amount;
    }
}

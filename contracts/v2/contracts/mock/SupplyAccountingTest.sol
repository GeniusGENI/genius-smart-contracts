pragma solidity 0.8.26;


contract SupplyAccountingTest {

    uint256 private _encapsulatedSupply;


    struct SupplyAccounting {
        uint256 normal;
        uint256 mining;
        uint256 exiled;
    }

    function saveSupply(SupplyAccounting memory s) public {
        _saveSupply(s);
    }

    function saveSupplyTuple(uint256 normal, uint256 mining, uint256 exiled) public {
        _saveSupplyTuple(normal, mining, exiled);
    }

    function _saveSupply(SupplyAccounting memory s) internal {
        // Extract the first 85 bits of each value
        // Pack the bits into _encapsulatedSupply
// TODO: probably must better to use (supply & mask) << placement
        unchecked {
            _encapsulatedSupply = (s.normal & ((1 << 85) - 1))
                | ((s.mining & ((1 << 85) - 1)) << 85)
                | ((s.exiled & ((1 << 86) - 1)) << 170);
        }
    }

    function _saveSupplyTuple(uint256 normal, uint256 mining, uint256 exiled) internal {
        // Extract the first 85 bits of each value
        // Pack the bits into _encapsulatedSupply
// TODO: probably must better to use (supply & mask) << placement
        unchecked {
            _encapsulatedSupply = (normal & ((1 << 85) - 1))
                | ((mining & ((1 << 85) - 1)) << 85)
                | ((exiled & ((1 << 86) - 1)) << 170);
        }
    }

    function supply() public view returns(SupplyAccounting memory) {
        // Extract the bits for each value
        uint256 normal;
        uint256 mining;
        uint256 exiled;

        unchecked {
    // TODO: gas optimization
    // Wouldn't this be faster to use an & mask and just 1 bit shift?
    // For example, mining = _encapsulatedSupply & ERC1618_MINING_SUPPLY_MASK << 85;
            normal = _encapsulatedSupply & ((1 << 85) - 1);
            mining = (_encapsulatedSupply >> 85) & ((1 << 85) - 1);
            exiled = (_encapsulatedSupply >> 170) & ((1 << 86) - 1);
        }

    // TODO: discuss
    // would probably be better on gas to simply return a tuple of 3 uint256's
    // ....right? ;x Let's do the thing that is less gas ;x
    //
    // Also, we do not need to check the math, right? Please use unchecked here.
        // Return the SupplyAccounting struct
        return SupplyAccounting({
            normal: normal,
            mining: mining,
            exiled: exiled
        });
    }

    function supplyReturnTuple() public view returns(uint256 normal, uint256 mining, uint256 exiled) {
         unchecked {
    // TODO: gas optimization
    // Wouldn't this be faster to use an & mask and just 1 bit shift?
    // For example, mining = _encapsulatedSupply & ERC1618_MINING_SUPPLY_MASK << 85;
            normal = _encapsulatedSupply & ((1 << 85) - 1);
            mining = (_encapsulatedSupply >> 85) & ((1 << 85) - 1);
            exiled = (_encapsulatedSupply >> 170) & ((1 << 86) - 1);
        } 
    }
}

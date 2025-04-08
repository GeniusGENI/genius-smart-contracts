pragma solidity 0.8.26;


contract SupplyAccountingTest {

    uint256 private _encapsulatedSupply;


    struct SupplyAccounting {
        uint256 normal;
        uint256 mining;
        uint256 exiled;
    }

    struct SupplyAccountingStorage {
        // The Normal Supply's max storage size (with `overage`) is 85 bits.
        // If the digit precision is 18, then the maximum value is a little over
        // ~38.6 Million fungible tokens.  It is recommended to use a precision
        // of 8 or 9 digits, maximum.  Using 9 digits gives a maximum Normal
        // Supply of ~38.6 Quintillion fungible tokens.
        uint80 normal;

// TODO: ^-- rename this to "normal".  This is the token's "normal" state, or
// a state other than "mining" or "exiled" :)  It is "normal" for the tokens to
// be "admitted" (no-longer in exile) as that is the goal for the human beings:
// to have the supply NOT exiled and NOT mining, which will be given a default
// name such as "normal".

        // TODO: for the ERC1618 standard, this will simply be called the
        // "transferable" supply.  It is the supply that is transferable in only
        // 1 transaction.  The other supplies take more than 1 transaction:
        //
        //      1. Normal Supply: requires only 1 transaction to transfer
        //          Transfer time takes 1 network block.
        //      2. Mining Supply: requires 2-3 transactions to transfer
        //          Transfer time can take 24-25 hours.
        //      3. Exiled Supply: requires 2 transactions to transfer
        //          Transfer time takes at least 24 hours, but it can also take
        //          over 100,000 hours depending on the contract's policy!
        //
        // Furthermore, the contract may not be able to determine how much of
        // the Exiled Supply can be transferred.

        // TODO: the Miners contract will keep track of the Basic Supply that
        // locked up.  This way, with just 1 read from Supply Storage, we can
        // determine both the Advanced and Basic Supply.
        //
        // Therefore,
        //
        //      Adv Supply = SupplyStorage.mining - MinerContract#basicSupply

        // The Mining Supply's max storage size (with `overage`) is 85 bits.
        // {_lock} moves the normal supply to the mining supply, and
        // {_unlock} moves the mining supply to the normal supply.
        uint80 mining;

        // This should be considered the burned (or exiled) supply.  The
        // Exiled Supply's max storage size (with `overage`) is 86 bits.
        // {_exile} moves the normal supply to the exiled supply,
        // {_lockExile} "exiles the mining supply" moves the mining supply to
        //      the exiled supply, and
        // {_admit} moves the exiled supply back to the normal supply.

// When a Genius user performs Release Shares on a Miner, the mining supply is
// moved to both the normal supply (the Release Shares reward) and the burned
// supply (the principal that is waiting to possibly be minted again...)
//
// If we keep this behavior (instead of what is proposed below), can we have an
// implemented function:
//      {_lockExiledAndNormal}(A, B)
//      Moves the A tokens from the mining supply to the exiled supply and the
//          B tokens from the mining supply to the normal supply.
//
// PROPOSAL:
// But will it work to simply "unlock" the Release Shares reward...?
//
// See Lucid Chart:
//      GENI v2 -> Published Documents -> End Miner -> EM_06A Manage Payouts
//
// Linked Here:
// https://lucid.app/lucidchart/4daebc97-9dfe-4fa4-9ff8-809f0e89eba6/edit?viewport_loc=-1640%2C-194%2C3154%2C1746%2C0_0&invitationId=inv_539d3c90-a214-4d57-bdd2-be6ee5d0e367

        // which will remove a supply from the
        // minted Normal Supply and put it into the exiled supply.  Note that
        // there is also {_burn}, which simply removes from the normal supply and
        // affects the values of no other account.
        //
        uint80 exiled;

        // This is the amount of bits that are allowed to go over the uint80
        // storage amount.
        //
        // Bits 1-5: the Normal Supply's bits 81 through 85 (+5 bits extra)
        // Bits 6-10: the Mining Supply's bits 81 through 85 (+5 bits extra)
        // Bits 11-16: the Exiled Supply's bits 81 through 86 (+6 bits extra)
        uint16 overage;
    }

    function saveSupply(SupplyAccounting memory s) public {
        _saveSupply(s);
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
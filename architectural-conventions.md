# Genius Architectural Conventions

This file accumulates **architectural conventions** for the GSFC system — how the framework is organized, where things live, where things should be located, and where they should be programmed. These conventions describe the *system as a whole*, not how individual lines of Solidity are written (that's `coding-conventions.md`).

This file is independent of `/Users/testing/Downloads/genius-solidity-conventions.md` (the milestone #24 snapshot). Nothing from that file is imported here; entries below are added only as Robert raises them during code review.

Format:
- `#` = category
- `##` = rule
- Body: explanation, then **Bad** / **Good** code examples where applicable.

---

# Errors

## Public errors live in `LibGenius.sol`, organized by contract

If an error is one that the UI/Dapp (i.e. the application layer / end user) could encounter and needs to recognize, it is a **public error** and belongs in `contracts/v2/contracts/LibGenius.sol` — not in the contract file that throws it.

`LibGenius.sol` has an `ERROR CODES` section near the top of the file. Inside that section:

- Errors are grouped by the contract they refer to. A single-line comment introduces each group, e.g. `// Calendar Calculations`, `// Collateral (Vault) Related`.
- When an error is used by **both** `Auctions.sol` *and* `CollateralAuctions.sol`, the group header uses parenthesised notation: `// (Collateral) Auctions`. The parentheses around `Collateral` mean: "errors below apply to both Auctions and CollateralAuctions." Use the same parenthesised pattern for any future cross-contract error grouping.
- Every error name **must begin with `E`** (e.g. `EInvalidBid`, `EMustBidHigher`, `ENotEnoughWeight`). The `E` prefix marks it as a public, UI-facing error. Legacy errors named `Error*` are pre-convention and should be migrated when touched.

A contract file may still declare its own errors at file scope, but only for **private errors specific to this contract** — for example, migration-internal errors or v1-only errors that the public Dapp does not need to know about. Both `Auctions.sol` and `Core.sol` already carry comment blocks explaining this split (see `PRIVATE ERRORS SPECIFIC TO THIS CONTRACT` in `Auctions.sol`, and the Core.sol header note that `LibGenius.sol` is "public information for community developers").

**Bad** — public error declared inside a contract file (wrong location, wrong name):
```solidity
// contracts/v2/contracts/Auctions.sol
error NotEnoughWeight();

contract Auctions is GeniusCore {
    function offerMiner(...) external {
        ...
        if (weight < 500) {
            revert NotEnoughWeight();
        }
    }
}
```

**Good** — declared in `LibGenius.sol` under the right group, named with `E` prefix:
```solidity
// contracts/v2/contracts/LibGenius.sol
// (Collateral) Auctions
error EMustBid();
error EMustTxFirstBid();
error EAuctionEnded();
error EMustBidHigher();
error EInvalidAuction();
error EInvalidBid();
error EAuctionInProgress();
error ENotEnoughWeight();
```

```solidity
// contracts/v2/contracts/Auctions.sol
contract Auctions is GeniusCore {
    function offerMiner(...) external {
        ...
        if (weight < 500) {
            revert ENotEnoughWeight();
        }
    }
}
```

# Math

## All integer math floors by default; use `_ceiling` only when ceiling is explicitly required

Solidity integer division floors (truncates toward zero) and that is the **intended default behavior** for Genius math. Formulas should be written assuming floor; do not insert ceiling-rounding tricks (e.g., adding `denominator - 1` to the numerator) unless the rule being implemented explicitly requires a round-up.

When ceiling *is* required, use the helper already provided in `LibGenius.sol`:

```solidity
function _ceiling(uint256 a, uint256 m) pure returns (uint256)
```

Do not reimplement ceiling inline.

**Why:** Floor-default keeps every formula consistent in behavior and easy to audit. Mixing ceiling tricks into formulas (a) hides intent — the reader has to recognize the `+ denominator - 1` pattern to understand the math, and (b) increases the chance of subtle bugs at small-value boundaries where ceiling and floor diverge. Centralizing the ceiling operation in `_ceiling` makes any future change to ceiling semantics a one-place edit.

**Bad** — formula silently adds a ceiling adjustment:
```solidity
uint256 minBid = (
    auction.highestBid * (PHI_PRECISION + PHI_NPOW_1 / 1000)
    + PHI_PRECISION - 1
) / PHI_PRECISION;
```

**Good** — floor by default:
```solidity
uint256 minBid = auction.highestBid * (PHI_PRECISION + PHI_NPOW_1 / 1000) / PHI_PRECISION;
```

**Good** — explicit ceiling via the LibGenius helper, only when actually needed:
```solidity
uint256 result = _ceiling(
    auction.highestBid * (PHI_PRECISION + PHI_NPOW_1 / 1000),
    PHI_PRECISION
);
```

## All math must declare its overflow stance

Every arithmetic statement (`+`, `-`, `*`, `/`, `%`, `**`) that produces or assigns a value must be preceded by a comment declaring one of two stances:

1. **`// overflow not possible`** followed by a bit-budget proof showing the result fits in the destination type.
2. **`// overflow allowed by design: <reason>`** when wrap-around or truncation is intentional.

The stance applies whether or not the math is wrapped in `unchecked { ... }`. Inside `unchecked`, the stance is the justification for dropping the compiler's safety net; outside, it's documentation for reviewers.

**Example** (`CollateralAuctions.sol :: newBid`):

```solidity
// overflow not possible
// (2^104-1) * (2^90-1) + (2^90-1) = 194 bits
uint256 minBid;
unchecked {
    minBid = auction.highestBid
        * AUCTION_MIN_INC_MULTIPLE___PHI_PRECISION
        / PHI_PRECISION;
}
```

**Why:** Math is the most failure-prone code in a financial contract — the easiest to misread and the most expensive to get wrong. Forcing the author to write the proof or the design intent inline answers the question before the bug ships. A reviewer who can't audit the stance from the diff can't audit the math.

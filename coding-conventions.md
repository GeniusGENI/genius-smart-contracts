# Genius Coding Conventions

This file accumulates **Solidity language / coding conventions** for the GSFC project — how to write the Solidity code itself. Analogous to Python's PEP 8: language idioms, gas patterns, style rules at the code-line level. For *system-level* organization rules, see `architectural-conventions.md`.

Entries are added only as Robert raises them during code review.

Format:
- `#` = category
- `##` = rule
- Body: explanation, then **Bad** / **Good** code examples where applicable.

---

# Formatting

## Space between a control-flow keyword and its opening parenthesis

Always put a single space between a control-flow keyword (`if`, `for`, `while`, `do`, `return`, `revert`, etc.) and the `(` that follows it.

**Bad:**
```solidity
if(weight < 500) {
    revert ENotEnoughWeight();
}
```

**Good:**
```solidity
if (weight < 500) {
    revert ENotEnoughWeight();
}
```

## Indent body of a brace-block one level (4 spaces) deeper than its opening line

Statements inside `{ ... }` are indented exactly one level (4 spaces) past the indentation of the line that opens the block. Off-by-one indentation is a defect — it looks like the statement sits at the same scope as the opener.

**Bad:**
```solidity
        if (_bid < minBid) {
        revert EMustBidHigher();
        }
```

**Good:**
```solidity
        if (_bid < minBid) {
            revert EMustBidHigher();
        }
```

## No consecutive blank lines

Use a single blank line to separate logical blocks. Two or more consecutive blank lines is noise.

**Bad:**
```solidity
        if (_bid < minBid) {
            revert EMustBidHigher();
        }


        // STEP 3: update the auction's highest bid(der)
```

**Good:**
```solidity
        if (_bid < minBid) {
            revert EMustBidHigher();
        }

        // STEP 3: update the auction's highest bid(der)
```

## Lines must be 80 characters or less

Hard limit: every line of Solidity should fit within 80 characters. When an expression doesn't fit, break it across multiple lines for readability. The continuation lines use **normal indentation** — one additional level (4 spaces) past the start of the statement. Do not over-indent (e.g., aligning with a `(` deep in the line). Keep continuation indentation consistent.

When breaking a math expression, put the binary operator (`*`, `/`, `+`, `-`) at the **start** of each continuation line so the operation being applied is visible at a glance.

**Bad** — 98 chars, runs off the screen:
```solidity
        uint256 minBid = auction.highestBid * (PHI_PRECISION + PHI_NPOW_1 / 1000) / PHI_PRECISION;
```

**Bad** — broken but over-indented to align with `=`, which is inconsistent and hard to maintain:
```solidity
        uint256 minBid = auction.highestBid
                       * (PHI_PRECISION + PHI_NPOW_1 / 1000)
                       / PHI_PRECISION;
```

**Good** — broken with one level of continuation indent, leading operators:
```solidity
        uint256 minBid = auction.highestBid
            * (PHI_PRECISION + PHI_NPOW_1 / 1000)
            / PHI_PRECISION;
```

## Every file must end with a newline character

Source files must terminate with a `\n` byte. Many tools (POSIX text utilities, diff viewers, lint rules) treat the absence of a final newline as a defect; GitHub's diff view explicitly flags it with a `⊖` marker on the last line. A file without a trailing newline also breaks `cat`-concatenation and corrupts line counts reported by tools like `wc -l`.

This applies to **every** text file in the repo — Solidity, JavaScript, JSON, Markdown, shell scripts, configs.

**Bad** — file ends with the last line of code and no newline byte:
```
        )).to.emit(editionContractV2, "TransferSingle");
      });
  });
});⏎  ← no trailing \n
```

**Good** — final line is followed by a single `\n`:
```
        )).to.emit(editionContractV2, "TransferSingle");
      });
  });
});
⏎  ← trailing \n present
```

---

# Naming

## Constants scaled by a precision factor name that factor with three underscores

When a Solidity constant is stored pre-scaled by a precision factor (so its on-chain value is `value * SOMETHING_PRECISION`), the name must end with three underscores followed by the precision constant's name. The triple underscore makes the precision marker visually distinct from the rest of the identifier, so readers know at a glance that the constant is upscaled.

**Bad:**
```solidity
uint256 constant AUCTION_MIN_INC_MULTIPLE = PHI_PRECISION + PHI_NPOW_1 / 1000;
```

The reader can't tell from the name that this number is stored in `PHI_PRECISION` units.

**Good:**
```solidity
uint256 constant AUCTION_MIN_INC_MULTIPLE___PHI_PRECISION
    = PHI_PRECISION + PHI_NPOW_1 / 1000;
```

The `___PHI_PRECISION` suffix tells the reader: this constant is scaled by `PHI_PRECISION`; divide by `PHI_PRECISION` to get the human-readable value.

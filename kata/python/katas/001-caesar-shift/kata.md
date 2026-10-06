# 001 - Caesar shift

**Level**: 1 (string/sequence basics)

## Goal

Shift every ASCII letter in `text` by `shift` positions in the alphabet, wrapping around
at the ends. Non-letters pass through unchanged. Preserve letter case.

## Signature

```python
def caesar_shift(text: str, shift: int) -> str: ...
```

## Examples

```
caesar_shift("abc", 2)        == "cde"
caesar_shift("xyz", 3)        == "abc"
caesar_shift("Hello, World!", 5) == "Mjqqt, Btwqi!"
caesar_shift("abc", 0)        == "abc"
```

## Constraints

- `shift` may be larger than 26, or negative. `caesar_shift("abc", 27)` is
  `caesar_shift("abc", 1)`, and `caesar_shift("abc", -1)` is `"zab"`.
- Return a new string. Do not mutate the argument.
- Empty input returns empty output.
- Characters outside `a-z` / `A-Z` (digits, punctuation, spaces, accented letters) are
  not shifted.

## What to think about

Two things in tension: the alphabet is circular, so shifting past `z` must wrap. And
`shift` is unbounded, so it has to be reduced before it is used. The order of those two
operations matters.

Think about what builtins give you for free here, and what they do not.

## Tests

Write `test_solution.py` yourself. Cover at least: empty string, the wrap in both
directions, `shift` >= 26 and negative, case preservation, and a non-letter character.
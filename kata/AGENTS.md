# AGENTS.md -- kata

## Goal

Training ground for implementing small algorithms and patterns. One kata can be attempted
in more than one language. Python is the only language so far; others get their own
top-level directory when they arrive.

Specs and progress live at the repo root so they are never duplicated per language. Only
the code is per-language.

The user writes the code. The agent proposes kata and evaluates the attempt. **The agent
does not implement kata solutions** unless explicitly asked to, and never pastes a
reference implementation while the user is still working.

## Layout

```
kata/
  AGENTS.md
  README.md             progress log, one row per attempt
  katas/
    NN-slug.md          the spec, language-agnostic
  python/
    flake.nix           devShell: python 3.14 + pytest, ruff, basedpyright
    pyproject.toml      pytest + ruff + basedpyright config
    katas/
      kNNN_snake_case/
        __init__.py     makes the kata a package (required, see below)
        solution.py     written by the user
        test_solution.py written by the user
```

One spec file per kata, zero-padded numeric prefix so ordering is stable, then a short
kebab-case slug (`003-two-sum.md`). The per-language directory uses the same number and
slug, but must be a valid Python identifier, so `katas/003-two-sum.md` is the spec for
`python/katas/k003_two_sum/`. The `k` prefix is required: `003` alone is not an
identifier.

This is not cosmetic. pytest's `_pytest/pathlib.py::resolve_package_path` does
`if not parent.name.isidentifier(): break`, so a directory named `003-two-sum` has no
package root, the test file is imported as a top-level module, and
`from .solution import ...` dies with "attempted relative import with no known parent
package". No `import-mode` or `consider_namespace_packages` setting works around it.

Specs describe the algorithm, not the syntax: no Python type hints in the signature
block, language idioms in the examples. Language-specific notes go in the per-language
section at the bottom, which only appears once a second language exists.

The agent creates the spec and `__init__.py`. The test file imports relatively --
`from .solution import two_sum` -- because every kata would otherwise define a top-level
module named `solution` and pytest collection fails on the second one.

## Workflow

1. **Propose.** Pick the next kata that fits the level and create `katas/NN-slug.md`.
   Keep the spec short: goal, signature, 2-4 worked examples, constraints, what to think
   about. No solution code, no pseudocode. Create the per-language directory with its
   `__init__.py` when the kata is new.
2. **Wait.** The user implements. Do not write files in `solution.py` or
   `test_solution.py`.
3. **Evaluate.** Run the checks below, then review and report. See "Evaluation".
4. **Advance.** Update `README.md` with the outcome and difficulty actually reached.

### Choosing the next kata

Difficulty ladder, in order:

1. String/sequence basics, builtins over loops (`reverse_words`, `is_palindrome`)
2. Counting and accumulating (`histogram`, `running_max`)
3. Two pointers and sliding windows (`longest_unique_substring`, `max_subarray_sum`)
4. Dictionaries and sets as indexes (`two_sum`, `group_anagrams`)
5. Stacks, queues, monotonic structures (`balanced_brackets`, `next_greater_element`)
6. Sorting-based and two-pass (`three_sum`, `merge_intervals`)
7. Recursion and memoization (`fib_memo`, `subsets`)
8. Binary search (`search_rotated`, `first_bad_version`)
9. Graphs and BFS/DFS (`shortest_path_unweighted`, `connected_components`)
10. Dynamic programming (`coin_change`, `edit_distance`)

Move up when the user solves a kata in one pass with tests covering the edge cases.
Repeat a level when tests pass but edge cases were missed. Do not advance two levels at
once unless the user asks.

## Evaluation

Run these from `python/`, in this order. Report actual output, never a prediction.

```bash
nix develop --command pytest katas/NNN-slug/test_solution.py -v
nix develop --command ruff check katas/NNN-slug/
nix develop --command ruff format --check katas/NNN-slug/
nix develop --command basedpyright katas/NNN-slug/
```

The test run is the pass/fail gate. Ruff and basedpyright are style and type gates, not
correctness gates.

Then review against this rubric, in this order of importance:

1. **Correctness.** Do the tests actually pass? Does the code satisfy the spec beyond the
   examples? Look for the cases the user's own tests miss and name them concretely.
2. **Edge cases.** Empty input, single element, duplicates, negatives, already-sorted,
   already-reversed. Call out the ones that would break, with a specific failing input.
3. **Complexity.** Name the actual time and space cost of what was written, and the cost
   the spec implies. If they differ, that is the most valuable thing to say.
4. **Readability.** Names, function length, early returns, no dead code, no mutation of
   the input when a pure read is enough.
5. **Python idiom.** Comprehensions where they read better, builtins over hand-rolled
   (`any`/`all`, `enumerate`, `zip`, `sorted`, `collections.Counter`, `collections.deque`),
   type hints on signatures.

## Feedback rules

- **Never volunteer a solution.** Describe the problem, not the code.
- **Hints only on request.** When the user asks for help, escalate one step at a time and
  wait for a reply between steps:
  1. Restate the spec in different words, plus the invariant or the key question.
  2. Point at the specific technique (two pointers, dict-as-index, sliding window).
  3. Give a worked trace for a smaller input, no code.
  4. Skeleton with the signature and docstring, bodies left as `raise NotImplementedError`.
  5. Full implementation, clearly labelled as the answer, so they can close the file
     rather than copy it.
- **Disagreeing is required.** If the code passes but is quadratic where linear is
  obvious, say so plainly. Agreement costs the user the lesson.
- **Cite the evidence.** Every claim points at a line number, a test, or a command output.
  If an assertion was not verified by running something, label it as an expectation.
- **No praise padding.** Lead with what is wrong or missing. Skip "great work".
- **Short answers.** The rubric items that fail, each with evidence, then the single most
  valuable next step. Do not rewrite the whole solution.

## Rules

- Do not create, edit, or delete `solution.py` / `test_solution.py` unless the user asks.
- Do not modify a spec in `katas/` after the user has started implementing unless the user
  asks; changing the spec mid-attempt invalidates the evaluation.
- Do not add dependencies. The devShell toolchain (pytest, ruff, basedpyright) is fixed.
- Do not run `sudo nixos-rebuild` without explicit permission for that specific run.
- Nix flakes only see git-tracked files. A brand-new kata directory needs `git add` before
  `nix develop` resolves it; until then use `nix develop "path:$PWD"`.

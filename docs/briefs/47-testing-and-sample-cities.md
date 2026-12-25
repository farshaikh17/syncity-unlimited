# 47. Testing, then sample cities (25 December)

Start testing when your own technical tasks are done.

## V3-881. Testing
The list of checks, owners and results is **`docs/TESTS.md`**. Read it first; it says when a check may be skipped. Write each check as `tests/test_<name>.gd`, or drive the game with clicks in a script. Fix a small fault in the same pull request; otherwise record it in the register. Never weaken a check.

The owner's own play test and the final round (V3-818) stay last.

## V3-882. Sample cities on every map
Build on the V3-801 script, `tools/sample_city.gd`: one finished city for every map type and one for the Mumbai map, made by the script so it can be rebuilt. Each must load, run a year without errors and grow (extend the V3-802 check). Owner: ChatGPT. Start after testing.

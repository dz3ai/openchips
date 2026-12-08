# 2E · CDC gap probe

Question (impl-plan §2E): "CDC = linter-only" — measure real detection rate.

## Test design
`cdc_sensitive.v`: two clock domains (clk_a/clk_b) + async reset, with 3 planted
REAL register-to-register CDC defects and 2 correct constructs as controls:

| id  | construct                                             | kind    |
|-----|-------------------------------------------------------|---------|
| BUG1| single-bit async control captured by clk_b FF, no sync| defect  |
| BUG2| 8-bit bus captured by clk_b FF, no gray/handshake     | defect  |
| BUG3| clk_a-domain async reset used on a clk_b FF, no sync  | defect  |
| OK1 | single-bit with 2-FF synchronizer                     | correct |
| OK2 | FIFO pointer gray-coded across domains                | correct |

Every sink is consumed by an output so nothing is optimized away.

## Results
| tool                         | outcome                                              |
|------------------------------|------------------------------------------------------|
| verilator --lint-only -Wall  | 0 CDC detections (only generic lint; no CDC flags)   |
| yosys `check`                | 0 CDC (comb loops / driver conflicts only)           |
| cdc_snitch (Bedrock, WIP)    | real bugs 0/3 detected; OK2 gray code -> BAD x2 (FP) |

cdc_snitch per-bug: BUG1 missing from report; BUG2 -> OKX ("maybe OK");
BUG3 missing (reset not modeled as a domain); OK2 rptr_gray -> BAD (false
positive, gray coding unknown). Root cause: its "CDC" class needs a manual
`magic_cdc` attribute that is never set, so unplanned crossings default to OKX.

## Reproduce
    verilator --lint-only -Wall cdc_sensitive.v
    yosys -p "read_verilog cdc_sensitive.v; script $VENDOR/cdc_snitch_proc.ys; write_json cdc.json"
    python3 $VENDOR/cdc_snitch.py -o cdc_report.txt cdc.json

## Verdict
CDC gap fully open. No signoff-grade open-source CDC tool; best open option is a
manual-annotation scaffold that still misses real bugs and false-positives correct
gray code. See vault note 2e-signoff-gap-notes.

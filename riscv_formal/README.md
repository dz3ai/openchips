# riscv-formal adaptation for upstream SERV

Local adaptation that runs [riscv-formal](https://github.com/olofk/riscv-formal)
against the **upstream** `olofk/serv` RTL (the `serv/` submodule, W=4 servile
variant parameters), instead of the `qerv_*` servile fork the upstream
riscv-formal `cores/serv` config targets (qerv has been merged into olofk/serv
as parameterized `serv_*` modules).

Tool pin: riscv-formal @ `07f1eed` (clone into `vendor/riscv-formal/`,
git-ignored; see main README for the exact commands).

## Files

| File | Role |
|------|------|
| `serv_local.cfg` | adapted genchecks config: `serv-src/rtl/serv_*.v` file list, `wrapper_serv.sv`, `solver bitwuzla`, depth table |
| `wrapper_serv.sv` | RVFI wrapper instantiated against upstream `serv_rf_top` (`sed 's/qerv_rf_top/serv_rf_top/'` of upstream `wrapper.sv`) |
| `run_batch.sh` | batch runner: all 43 checks, 2 concurrent sby jobs (RAM-friendly), per-check status log |

## Regenerate + run

```bash
cd vendor/riscv-formal/cores/serv          # tool clone, pin 07f1eed
ln -sfn ../../../../serv serv-src          # upstream serv submodule as "serv-src"
cp ../../../riscv_formal/serv_local.cfg ../../../riscv_formal/wrapper_serv.sv .
python3 ../../checks/genchecks.py serv_local   # → 43 checks in serv_local/
cp ../../../riscv_formal/run_batch.sh serv_local/
cd serv_local && ./run_batch.sh               # ~2 h at -P2 on this class of machine
```

## Results (2026-12-08, bitwuzla 0.11.1, yosys 0.71)

- `reg_ch0` (RVFI register consistency, BMC depth 41): **PASS in 5 min 02 s**.
  z3 could not finish the same check (>30 min stalled at step 40) —
  **always use bitwuzla here**.
- Full 43-check batch: see main README results table (updated per run).

## Gotchas

- The `RISCV_FORMAL` / `RISCV_FORMAL_NRET` / XLEN defines are injected by the
  generated `defines.sv` — no manual `-D` needed.
- `genchecks.py` writes the sby `read` line from the cfg `[verilog-files]`
  section; if you edit the file list, regenerate.
- sby engine line comes from `solver <name>` → `smtbmc <name>` (first
  positional arg of yosys-smtbmc is the solver).
- Watch system RAM: each bitwuzla job peaks ~0.5–1 GB; `run_batch.sh` is
  capped at 2 concurrent jobs for that reason.
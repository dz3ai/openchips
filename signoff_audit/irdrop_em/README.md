# 2E · Dynamic IR/EM gap probe

No local artifacts: static-IR evidence is run 4's
`../../serv-librelane/runs/serv-sky130-4/56-openroad-irdropreport/irdrop.rpt`
(VPWR worst 0.04%, VGND worst 0.02% @ nom_tt_025C_1v80, total power 7.01 mW —
`analyze_power_grid`, i.e. STATIC, power-derived voltage_file, not vector/time-based).

OpenROAD ToolLimitations states there is no Voltus/RedHawk-class counterpart.
Ecosystem check: dynamic (vector-based, time-dependent) IR/EM signoff exists only as
Cadence Voltus + Synopsys RedHawk-SC (proprietary); GitHub "IR-Drop-Predictor" is a
hobbyist ML model; PDNSim/EMSpice/PROTON are academic prototypes.

Verdict: static IR covered by OpenROAD; dynamic IR/EM is a complete gap -> commercial
required. Confirmed absent, recorded as a knowledge note. See vault note 2e-signoff-gap-notes.

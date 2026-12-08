# 2E · UPF low-power gap probe (OpenROAD)

Question (impl-plan §2E): OpenROAD "only reads/writes UPF" — how far does it actually get?

Environment: librelane 3.0.17 container, OpenROAD `dcf3613` (2026-02-17), sky130_fd_sc_hd.

## What works
- `read_upf` parses power domains, power switches, isolation, level shifters, domain voltage.
- `write_upf` round-trips a domain + isolation + level-shifter + voltage UPF -> valid output
  (see `out_nosw.upf`).
- Command set present: create_power_domain / create_power_switch / set_isolation /
  set_level_shifter / set_domain_voltage / create_voltage_domain / assign_power_net /
  assign_ground_net / map_power_switch / report_voltage_domains / read_upf / write_upf.

## What is broken / missing (the gap)
1. `write_upf` **segfaults** (Signal 11) when a power switch is present —
   `upf::UPFWriter::writePowerSwitchPortMap -> odb::dbMaster::getMaster`. Reproducible
   (`best.upf` has a switch -> crash; `nosw.upf` without switch -> OK).
2. `assign_power_net` / `assign_ground_net` fail with `ODB-0329 group does not exist` on a
   linked design -> supply-net binding is unusable in this flow.
3. Multi-domain: a 2nd `create_power_domain -elements .` collides with the top domain;
   instance-scoped child domains are fragile.
4. Missing IEEE 1801 supply infrastructure (OpenROAD issue #5617, still open):
   `create_supply_net/port/set`, `connect_supply_net`, `add_port_state`, `create_pst`,
   `upf_version`, and `create_power_domain -supply/-include_scope`,
   `set_isolation -isolation_supply/-sink/-source`.
5. Not wired into automated P&R (OpenROAD ToolLimitations): one logic power domain per
   P&R block; isolation / level-shifter / power-management cells must be inserted manually.

## Verdict
OpenROAD ships a *parser + a few power-intent commands*, not a usable low-power signoff
path. Enough to annotate intent, not enough to implement or verify multi-domain power.
Matches impl-plan's "OpenROAD only reads/writes" — confirmed, with a concrete crash bug.

## Reproduce
    podman run --rm -v $PWD:/w -v $SKY130:/pdk:ro -w /w ghcr.io/librelane/librelane:3.0.17 \
      openroad -no_init -exit run_nosw.tcl     # OK round-trip
    ... run_best.tcl                            # segfault on write_upf (has power switch)

# 2E · Signoff parasitic extraction (OpenRCX)

No local artifacts: OpenRCX evidence is taken from run 4 of the SERV/sky130 flow.
See `../../serv-librelane/runs/serv-sky130-4/54-openroad-rcx/{min,nom,max}/rcx.log`
and `../../serv-librelane/runs/serv-sky130-4/final/spef/`.

Key numbers (run 4): 7325 nets, 100% wire coverage, coupling caps 56558/57014/57794
(min/nom/max), rsegs 31405/32339/41259, ~0.9s/corner, 149 MiB peak. Three corners via
`rules.openrcx.sky130A.{min,nom,max}.calibre`. SPEF -> SDF -> STA chain intact.

Commercial comparison (StarRC/QRC): unevaluable — no commercial tooling locally.
Verdict: gap essentially closed (functional, signoff-shaped); accuracy vs commercial
unverifiable here. See vault note 2e-signoff-gap-notes.

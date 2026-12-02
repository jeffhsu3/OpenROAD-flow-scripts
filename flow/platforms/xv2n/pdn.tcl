####################################
# global connections
####################################
add_global_connection -net {vdd} -inst_pattern {.*} -pin_pattern {^vdd$} -power
add_global_connection -net {vss} -inst_pattern {.*} -pin_pattern {^vss$} -ground
global_connect
####################################
# voltage domains
####################################
set_voltage_domain -name {CORE} -power {vdd} -ground {vss}
####################################
# standard cell grid (backside power: BPR -> BM1 -> BM2 -> BM3)
# Reaching BM3 (Canon KrF in P1/P2) exercises the cross-vendor ASML ArFi (BV2)
# to Canon KrF (BM3) backside alignment interface on every routed block.
####################################
define_pdn_grid -name {grid} -voltage_domains {CORE} -pins {BM3}
add_pdn_stripe -grid {grid} -layer {BPR} -width {0.032} -pitch {0.144} -offset {0} -followpins
# BM1 (ASML ArFi, vertical) perpendicular to BPR
add_pdn_stripe -grid {grid} -layer {BM1} -width {0.224} -spacing {0.112} \
  -pitch {1.792} -offset {0.896}
# BM2 (ASML ArFi, horizontal) perpendicular to BM1
add_pdn_stripe -grid {grid} -layer {BM2} -width {0.448} -spacing {0.112} \
  -pitch {1.792} -offset {0.896}
# BM3 (Canon KrF in P1/P2, vertical, 360 nm min width / 360 nm min space)
add_pdn_stripe -grid {grid} -layer {BM3} -width {0.360} -spacing {0.360} \
  -pitch {2.880} -offset {0.720}
add_pdn_connect -grid {grid} -layers {BPR BM1}
add_pdn_connect -grid {grid} -layers {BM1 BM2}
add_pdn_connect -grid {grid} -layers {BM2 BM3}

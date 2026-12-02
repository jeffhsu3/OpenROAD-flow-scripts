# XV2N ("cross-vendor 2 nm") platform: GT2N's 2 nm nanosheet + backside-power
# stack with Canon FPA-6400ES6a KrF mix-and-match rules, DUV/EUV multi-patterning
# colouring checks (Section E), and memory redundancy/MBIST rules (Section F).
#
# Standard-cell libraries (.lib, .lef, .gds) are shared directly from the sibling
# gt2n platform to avoid duplicating ~16 MB of cell collateral.
#
# XV2N knobs:
#   XV2N_PROFILE    P0 (all ASML reference), P1 (default: Canon fat/backside metals),
#                   or P2 (P1 + implants on Canon KrF; restricts synthesis/fill to
#                   w13 sheets because w31 cells fail NSEL.3/PSEL.3 under Canon KrF).
#   XV2N_CORNER     opt, nom (default), or pes (selects pessimistic tech LEF via
#                   enclosures when set to pes).
#   XV2N_DRC_LEVEL  cell, block (default), or chip (passed to KLayout `make drc`).

export PROCESS = 2

export XV2N_PROFILE   ?= P1
export XV2N_CORNER    ?= nom
export XV2N_DRC_LEVEL ?= block

GT2N_DIR = $(PLATFORM_DIR)/../gt2n

# Under P2 (implants on Canon KrF), w31 cells (16.5 nm NSEL/PSEL enclosure of ACT)
# fail NSEL.3/PSEL.3 in every corner, while w13 cells (25.5 nm) survive opt and nom.
ifeq ($(XV2N_PROFILE),P2)
  export XV2N_USE_W ?= w13
else
  export XV2N_USE_W ?= w31 w13
endif
export XV2N_USE_VT ?= lvt hvt svt ulvt elvt

export PRIMARY_W  = $(word 1, $(XV2N_USE_W))
export OTHER_W    = $(wordlist 2, $(words $(XV2N_USE_W)),  $(XV2N_USE_W))
export PRIMARY_VT = $(word 1, $(XV2N_USE_VT))
export OTHER_VT   = $(wordlist 2, $(words $(XV2N_USE_VT)), $(XV2N_USE_VT))

ALL_WVT     = $(foreach w,$(XV2N_USE_W), $(foreach vt,$(XV2N_USE_VT),$(w)_$(vt)))
PRIMARY_WVT = $(PRIMARY_W)_$(PRIMARY_VT)
OTHER_WVT   = $(filter-out $(PRIMARY_WVT),$(ALL_WVT))

#-----------------------------------------------------
# Tech/Libs
#-----------------------------------------------------
ifeq ($(XV2N_CORNER),pes)
  export TECH_LEF = $(PLATFORM_DIR)/lef/xv2n_tech_pes.lef
else
  export TECH_LEF = $(PLATFORM_DIR)/lef/xv2n_tech.lef
endif

export SC_LEF   = $(GT2N_DIR)/lef/gt2_6t_$(PRIMARY_WVT).lef
export ADDITIONAL_LEFS += $(foreach wvt,$(OTHER_WVT), \
                            $(GT2N_DIR)/lef/gt2_6t_$(wvt).lef)

export LIB_FILES = $(GT2N_DIR)/lib/gt2_6t_$(PRIMARY_WVT)_tt_0p7v25c.lib \
                   $(foreach wvt,$(OTHER_WVT), \
                     $(GT2N_DIR)/lib/gt2_6t_$(wvt)_tt_0p7v25c.lib) \
                   $(ADDITIONAL_LIBS)

export GDS_FILES = $(GT2N_DIR)/gds/gt2_6t_std_cells_$(PRIMARY_WVT).gds \
                   $(foreach wvt,$(OTHER_WVT), \
                     $(GT2N_DIR)/gds/gt2_6t_std_cells_$(wvt).gds) \
                   $(ADDITIONAL_GDS)

export DONT_USE_CELLS = $(foreach wvt,$(ALL_WVT), \
                          gt2_6t_filler_$(wvt) \
                          gt2_6t_tapfspdn_$(wvt) \
                          gt2_6t_tapbspdn_$(wvt) \
                          gt2_6t_decapcc_$(wvt) \
                          gt2_6t_tiehigh_$(wvt) \
                          gt2_6t_tielow_$(wvt)) \
                        $(if $(filter w31,$(XV2N_USE_W)), \
                          $(foreach vt,$(XV2N_USE_VT),gt2_6t_decapcc_sg_w31_$(vt)))

ONE_PITCH_W = $(if $(filter w13,$(XV2N_USE_W)),w13,$(PRIMARY_W))
DECAP_CELL  = $(if $(filter w31,$(1)),gt2_6t_decapcc_sg_$(1)_$(2),gt2_6t_decapcc_$(1)_$(2))

export FILL_CELLS ?= $(foreach vt,$(XV2N_USE_VT), \
                       gt2_6t_filler_$(ONE_PITCH_W)_$(vt)) \
                     $(foreach w,$(XV2N_USE_W), \
                       $(foreach vt,$(XV2N_USE_VT), \
                         $(call DECAP_CELL,$(w),$(vt))))

#-----------------------------------------------------
# Yosys / synthesis
#-----------------------------------------------------
export SYNTH_MINIMUM_KEEP_SIZE ?= 10000

export TIEHI_CELL_AND_PORT = gt2_6t_tiehigh_$(PRIMARY_WVT) Y
export TIELO_CELL_AND_PORT = gt2_6t_tielow_$(PRIMARY_WVT)  Y

export MIN_BUF_CELL_AND_PORTS = gt2_6t_buf_x1_$(PRIMARY_WVT) A Y

export LATCH_MAP_FILE   =
export CLKGATE_MAP_FILE = $(PLATFORM_DIR)/cells_clkgate.v
export ADDER_MAP_FILE   =

export ABC_DRIVER_CELL = gt2_6t_buf_x1_$(PRIMARY_WVT)
export ABC_LOAD_IN_FF  = 2.0

#--------------------------------------------------------
# Floorplan
#--------------------------------------------------------
export PLACE_SITE = gt2_6t

export IO_PLACER_H ?= M2
export IO_PLACER_V ?= M3

export PDN_TCL ?= $(PLATFORM_DIR)/pdn.tcl

export TAPCELL_TCL ?= $(PLATFORM_DIR)/tapcell.tcl
export TAP_CELL_NAME = gt2_6t_tapbspdn_$(ONE_PITCH_W)_$(PRIMARY_VT)

export RTLMP_MIN_CHANNEL_SIZE ?= 2.0 2.0

#---------------------------------------------------------
# Place
#---------------------------------------------------------
export PLACE_DENSITY ?= 0.40

#---------------------------------------------------------
# Route
#---------------------------------------------------------
export MIN_ROUTING_LAYER     = M2
export MIN_CLK_ROUTING_LAYER = M3

export FASTROUTE_TCL ?= $(PLATFORM_DIR)/fastroute.tcl

# KLayout technology file (drives GDS export)
export KLAYOUT_TECH_FILE = $(PLATFORM_DIR)/xv2n.lyt

# Full signoff DRC runs via gdscheck (standalone Rust checker, 20-50x faster than KLayout)
export GDSCHECK_EXE     ?= gdscheck
export GDSCHECK_PROCESS  = xv2n

ifeq ($(XV2N_DRC_LEVEL),chip)
  _XV2N_DEFAULT_SUITE = chip
else ifeq ($(XV2N_DRC_LEVEL),cell)
  ifeq ($(XV2N_PROFILE),P0)
    _XV2N_DEFAULT_SUITE = cell_p0
  else ifeq ($(XV2N_PROFILE),P2)
    _XV2N_DEFAULT_SUITE = cell_p2_$(XV2N_CORNER)
  else
    _XV2N_DEFAULT_SUITE = cell
  endif
else
  ifeq ($(XV2N_PROFILE),P0)
    _XV2N_DEFAULT_SUITE = p0
  else ifeq ($(XV2N_PROFILE),P2)
    _XV2N_DEFAULT_SUITE = p2_$(XV2N_CORNER)
  else
    _XV2N_DEFAULT_SUITE = p1_$(XV2N_CORNER)
  endif
endif

export GDSCHECK_SUITE   ?= $(_XV2N_DEFAULT_SUITE)
export GDSCHECK_OPTIONS ?=

#---------------------------------------------------------
# IR Drop
#---------------------------------------------------------
export PWR_NETS_VOLTAGES ?= vdd 0.7
export GND_NETS_VOLTAGES ?= vss 0.0
export IR_DROP_LAYER     ?= BPR

export DESIGN_NICKNAME = spi
export DESIGN_NAME     = spi
export PLATFORM        = xv2n

export VERILOG_FILES = $(DESIGN_HOME)/src/$(DESIGN_NICKNAME)/spi.v
export SDC_FILE      = $(DESIGN_HOME)/$(PLATFORM)/$(DESIGN_NICKNAME)/constraint.sdc

export CORE_UTILIZATION = 25
export CORE_MARGIN      = 0.5
export PLACE_DENSITY    = 0.40
export TNS_END_PERCENT  = 100

export MAX_ROUTING_LAYER = M5

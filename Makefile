# ============================================================
# Makefile — RV32I Pipelined Core (Verilator 5+)
# ============================================================
VERILATOR  = verilator
PYTHON     ?= python3
TOP_MODULE ?= tb_core
BUILD_DIR  = obj_dir
SIM_BIN    = $(BUILD_DIR)/V$(TOP_MODULE)

PROGRAM    ?= tb/programs/sample_hazards.s
MAX_CYCLES ?= 1000

# List rv32i_pkg.sv first so all modules see shared types
RTL_SRCS = rtl/rv32i_pkg.sv \
           rtl/regfile.sv \
           rtl/alu.sv \
           rtl/imem.sv \
           rtl/dmem.sv \
           rtl/if_stage.sv \
           rtl/id_stage.sv \
           rtl/ex_stage.sv \
           rtl/mem_stage.sv \
           rtl/wb_stage.sv \
           rtl/hazard_unit.sv \
           rtl/branch_predictor.sv \
           rtl/cache.sv \
           rtl/tlb.sv \
           rtl/core_top.sv

TB_SRCS  = tb/tb_core.sv

# Verilator 5 flags
VFLAGS = --binary --timing --trace --assert -Wall \
         --timescale 1ns/1ps \
         -Wno-DECLFILENAME -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM \
         --top-module $(TOP_MODULE) \
         --Mdir $(BUILD_DIR)

.PHONY: all build test assemble clean

all: test

build: $(SIM_BIN)

$(SIM_BIN): $(RTL_SRCS) $(TB_SRCS)
	$(VERILATOR) $(VFLAGS) $(RTL_SRCS) $(TB_SRCS)

test: build
	$(PYTHON) sw/run_test.py $(PROGRAM) --sim $(SIM_BIN) --max-cycles $(MAX_CYCLES)

assemble:
	$(PYTHON) sw/asm.py $(PROGRAM)

clean:
	rm -rf $(BUILD_DIR) $(COV_DIR) cov_report cov_annotated *.vcd retire_log.txt golden_log.txt *.dat *.csv

.PHONY: coverage coverage_clean verify_p0 verify_p1 verify_p2 verify_p3 verify_all

COV_DIR   = cov_out
TRAP_FLAG = $(if $(TRAP_VECTOR),--trap-vector $(TRAP_VECTOR),)

coverage:
	@mkdir -p $(COV_DIR)
	$(VERILATOR) $(VFLAGS) --coverage -DCOVERAGE $(RTL_SRCS) $(TB_SRCS)
	$(PYTHON) sw/run_test.py $(PROGRAM) --sim $(SIM_BIN) --max-cycles $(MAX_CYCLES) $(TRAP_FLAG)
	verilator_coverage --rank $(COV_DIR)/coverage.dat
	$(PYTHON) sw/gen_report.py $(COV_DIR)/coverage.dat $(COV_DIR)/assertion_stats.csv

coverage_clean:
	rm -rf $(COV_DIR) cov_report cov_annotated *.dat *.csv

verify_p0:
	$(MAKE) coverage PROGRAM=tb/programs/phase0_basic.s

verify_p1:
	$(MAKE) coverage PROGRAM=tb/programs/sample_hazards.s
	cp $(COV_DIR)/coverage.dat $(COV_DIR)/cov_p1a.dat && cp $(COV_DIR)/assertion_stats.csv $(COV_DIR)/ast_p1a.csv
	$(MAKE) coverage PROGRAM=tb/programs/p1_fwd_priority.s
	cp $(COV_DIR)/coverage.dat $(COV_DIR)/cov_p1b.dat && cp $(COV_DIR)/assertion_stats.csv $(COV_DIR)/ast_p1b.csv
	verilator_coverage --write $(COV_DIR)/cov_p1_merged.dat $(COV_DIR)/cov_p1a.dat $(COV_DIR)/cov_p1b.dat
	$(PYTHON) sw/gen_report.py $(COV_DIR)/cov_p1_merged.dat $(COV_DIR)/ast_p1a.csv $(COV_DIR)/ast_p1b.csv

verify_p2:
	$(MAKE) coverage PROGRAM=tb/programs/p2_branch_demo.s
	cp $(COV_DIR)/coverage.dat $(COV_DIR)/cov_p2a.dat && cp $(COV_DIR)/assertion_stats.csv $(COV_DIR)/ast_p2a.csv
	$(MAKE) coverage PROGRAM=tb/programs/p2_branch_all6_shadow.s
	cp $(COV_DIR)/coverage.dat $(COV_DIR)/cov_p2b.dat && cp $(COV_DIR)/assertion_stats.csv $(COV_DIR)/ast_p2b.csv
	$(MAKE) coverage PROGRAM=tb/programs/p2_exception_demo.s TRAP_VECTOR=0x100
	cp $(COV_DIR)/coverage.dat $(COV_DIR)/cov_p2c.dat && cp $(COV_DIR)/assertion_stats.csv $(COV_DIR)/ast_p2c.csv
	verilator_coverage --write $(COV_DIR)/cov_p2_merged.dat $(COV_DIR)/cov_p2a.dat $(COV_DIR)/cov_p2b.dat $(COV_DIR)/cov_p2c.dat
	$(PYTHON) sw/gen_report.py $(COV_DIR)/cov_p2_merged.dat $(COV_DIR)/ast_p2a.csv $(COV_DIR)/ast_p2b.csv $(COV_DIR)/ast_p2c.csv

verify_p3:
	$(MAKE) coverage PROGRAM=tb/programs/p3_cache_eviction.s

verify_all:
	$(MAKE) coverage PROGRAM=tb/programs/sample_hazards.s
	cp $(COV_DIR)/coverage.dat $(COV_DIR)/cov_p1a.dat && cp $(COV_DIR)/assertion_stats.csv $(COV_DIR)/ast_p1a.csv
	$(MAKE) coverage PROGRAM=tb/programs/p1_fwd_priority.s
	cp $(COV_DIR)/coverage.dat $(COV_DIR)/cov_p1b.dat && cp $(COV_DIR)/assertion_stats.csv $(COV_DIR)/ast_p1b.csv
	$(MAKE) coverage PROGRAM=tb/programs/p2_branch_demo.s
	cp $(COV_DIR)/coverage.dat $(COV_DIR)/cov_p2a.dat && cp $(COV_DIR)/assertion_stats.csv $(COV_DIR)/ast_p2a.csv
	$(MAKE) coverage PROGRAM=tb/programs/p2_branch_all6_shadow.s
	cp $(COV_DIR)/coverage.dat $(COV_DIR)/cov_p2b.dat && cp $(COV_DIR)/assertion_stats.csv $(COV_DIR)/ast_p2b.csv
	$(MAKE) coverage PROGRAM=tb/programs/p2_exception_demo.s TRAP_VECTOR=0x100
	cp $(COV_DIR)/coverage.dat $(COV_DIR)/cov_p2c.dat && cp $(COV_DIR)/assertion_stats.csv $(COV_DIR)/ast_p2c.csv
	$(MAKE) coverage PROGRAM=tb/programs/p3_cache_eviction.s
	cp $(COV_DIR)/coverage.dat $(COV_DIR)/cov_p3.dat && cp $(COV_DIR)/assertion_stats.csv $(COV_DIR)/ast_p3.csv
	verilator_coverage --write $(COV_DIR)/cov_merged.dat $(COV_DIR)/cov_p1a.dat $(COV_DIR)/cov_p1b.dat $(COV_DIR)/cov_p2a.dat $(COV_DIR)/cov_p2b.dat $(COV_DIR)/cov_p2c.dat $(COV_DIR)/cov_p3.dat
	$(PYTHON) sw/gen_report.py $(COV_DIR)/cov_merged.dat $(COV_DIR)/ast_p1a.csv $(COV_DIR)/ast_p1b.csv $(COV_DIR)/ast_p2a.csv $(COV_DIR)/ast_p2b.csv $(COV_DIR)/ast_p2c.csv $(COV_DIR)/ast_p3.csv

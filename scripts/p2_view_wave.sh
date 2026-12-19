#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

PROG="${1:-tb/programs/p2_branch_demo.s}"
shift || true

echo "== Building Verilator binary =="
make build

echo "== Running ${PROG} =="
python3 sw/run_test.py "${PROG}" "$@"

# Write full Phase 2 VaporView session file (dump.json) without exception group
cat > dump.json <<'EOF'
{
  "extensionVersion": "1.6.1",
  "displayTimeUnit": "ns",
  "autoReload": true,
  "displayedSignals": [
    {
      "dataType": "signal-group",
      "groupName": "Pipeline Stages",
      "collapseState": 2,
      "children": [
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "clk", "nameType": "custom", "customName": "Clock", "numberFormat": "binary", "colorIndex": 0 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "rst_n", "nameType": "custom", "customName": "Reset (active-low)", "numberFormat": "binary", "colorIndex": 0 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "if_pc", "nameType": "custom", "customName": "Fetch PC (IF)", "numberFormat": "hexadecimal", "colorIndex": 1 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "ifid_pc_q", "nameType": "custom", "customName": "Decode PC (IF/ID)", "numberFormat": "hexadecimal", "colorIndex": 2 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "idex_pc_q", "nameType": "custom", "customName": "Execute PC (ID/EX)", "numberFormat": "hexadecimal", "colorIndex": 3 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "exmem_pc_q", "nameType": "custom", "customName": "Memory PC (EX/MEM)", "numberFormat": "hexadecimal", "colorIndex": 4 }
      ]
    },
    {
      "dataType": "signal-group",
      "groupName": "Branch Predictor (BHT+BTB)",
      "collapseState": 2,
      "children": [
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut", "branch_predictor_inst"], "name": "btb_hit", "nameType": "custom", "customName": "BTB Hit (IF)", "numberFormat": "binary", "colorIndex": 5 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut", "branch_predictor_inst"], "name": "fetch_bht_state", "nameType": "custom", "customName": "IF BHT Counter (2-bit)", "numberFormat": "binary", "colorIndex": 5 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "pred_taken_if", "nameType": "custom", "customName": "IF Predicted Taken", "numberFormat": "binary", "colorIndex": 5 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "pred_target_if", "nameType": "custom", "customName": "IF Predicted Target PC", "numberFormat": "hexadecimal", "colorIndex": 5 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "branch_taken_ex", "nameType": "custom", "customName": "EX Branch Actually Taken", "numberFormat": "binary", "colorIndex": 6 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "redirect_ex", "nameType": "custom", "customName": "EX Mispredict / Jump Flush", "numberFormat": "binary", "colorIndex": 7 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "redirect_target_ex", "nameType": "custom", "customName": "EX Redirect Target PC", "numberFormat": "hexadecimal", "colorIndex": 7 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "bp_update_en", "nameType": "custom", "customName": "BTB/BHT Update Enable", "numberFormat": "binary", "colorIndex": 2 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut", "branch_predictor_inst"], "name": "update_bht_cur", "nameType": "custom", "customName": "EX BHT Counter Before", "numberFormat": "binary", "colorIndex": 2 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut", "branch_predictor_inst"], "name": "update_bht_next", "nameType": "custom", "customName": "EX BHT Counter Next", "numberFormat": "binary", "colorIndex": 2 }
      ]
    },
    {
      "dataType": "signal-group",
      "groupName": "Writeback & CPI Counters",
      "collapseState": 2,
      "children": [
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "wb_rd_we", "nameType": "custom", "customName": "WB RegWrite Enable", "numberFormat": "binary", "colorIndex": 3 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "wb_rd_addr", "nameType": "custom", "customName": "WB Dest Register (rd)", "numberFormat": "decimal", "colorIndex": 3 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "wb_rd_data", "nameType": "custom", "customName": "WB Write Data", "numberFormat": "hexadecimal", "colorIndex": 3 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "perf_cycles_q", "nameType": "custom", "customName": "Total Cycles", "numberFormat": "decimal", "colorIndex": 4 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "perf_retired_q", "nameType": "custom", "customName": "Retired Instructions", "numberFormat": "decimal", "colorIndex": 4 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "perf_stall_flush_q", "nameType": "custom", "customName": "Stall / Flush Cycles", "numberFormat": "decimal", "colorIndex": 7 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "perf_branches_q", "nameType": "custom", "customName": "Conditional Branches", "numberFormat": "decimal", "colorIndex": 5 },
        { "dataType": "netlist-variable", "scopePath": ["TOP", "tb_core", "dut"], "name": "perf_branch_mispredicts_q", "nameType": "custom", "customName": "Branch Mispredictions", "numberFormat": "decimal", "colorIndex": 7 }
      ]
    }
  ]
}
EOF

python3 - <<'PY'
targets = {"perf_cycles_q", "perf_retired_q", "perf_stall_flush_q", "perf_branches_q", "perf_branch_mispredicts_q"}
codes, vals = {}, {}
lines = open("dump.vcd", encoding="utf-8").read().splitlines()
start = 0
for i, l in enumerate(lines):
    s = l.strip()
    if s.startswith("$var"):
        p = s.split()
        if p[4] in targets:
            codes[p[3]] = p[4]
            vals[p[4]] = 0
    elif s.startswith("$enddefinitions"):
        start = i + 1
        break
for l in lines[start:]:
    s = l.strip()
    if s.startswith(("b", "B")):
        v, c = s[1:].split()
        if c in codes and "x" not in v.lower() and "z" not in v.lower():
            vals[codes[c]] = int(v, 2)
cyc = vals.get("perf_cycles_q", 0)
ret = vals.get("perf_retired_q", 0)
stf = vals.get("perf_stall_flush_q", 0)
br = vals.get("perf_branches_q", 0)
mis = vals.get("perf_branch_mispredicts_q", 0)
print(f"== Performance Summary: Cycles={cyc} | Retired={ret} | Stalls/Flushes={stf} | CPI={cyc/ret if ret else 0:.3f} | Branches={br} | Mispredicts={mis} ({100*mis/br if br else 0:.2f}%) ==")
PY

echo "== Waveform ready: open dump.vcd in VS Code (VaporView auto-loads all 24 Phase 2 signals) =="

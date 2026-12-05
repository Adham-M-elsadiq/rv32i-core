# Phase 1: Pipeline Hazards, Forwarding & Load-Use Stalling

---

### 1.1 Design Summary
* **Forwarding (`rtl/hazard_unit.sv`):**
  * `EX/MEM` vs. `MEM/WB` priority (`fwd_a_sel`, `fwd_b_sel`):
  * `x0` protection (`rd == 5'd0` never forwarded):
* **Load-Use Stalling (`stall_if`, `stall_id`, `bubble_ex`):**
  * 1-cycle stall condition and pipeline bubble insertion:

---

### 1.2 Verification Testbenches & Test Cases
| Test File (`.s`) | Target Hazard / Scenario | Expected Result | Status (PASS/FAIL) |
| :--- | :--- | :--- | :---: |
| `tb/programs/sample_hazards.s` | Baseline RAW + load-use | Matches `golden_model.py` | |
| `tb/programs/p1_...` | | | |

* Waveform screenshot placeholder(s):
  * `![Phase 1 Forwarding & Load-Use Stall Waveform](../figures/p1_hazards.png)`
  * *Caption:*

---

### 1.3 Explicit AI Usage (Phase 1)
* **Tool(s) Used:**
* **Prompts / Questions Asked:**
* **AI Output Summary:**
* **Verification & Corrections:**

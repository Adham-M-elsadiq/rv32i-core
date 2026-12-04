# Phase 2: Exceptions & Branch Prediction

---

### 2.1 Design Summary
* **Exceptions:**
  * Illegal instructions, `ECALL`, and misaligned load/store detection:
  * Precise pipeline flush and PC redirect to trap handler address:
* **Branch Predictor (`rtl/branch_predictor.sv`):**
  * BHT size, 2-bit saturating counter FSM, BTB organization, and misprediction recovery:

---

### 2.2 Verification Testbenches, Test Cases & CPI Comparison
| Test File (`.s`) | Target Scenario (Branch / Exception / Shadow) | Expected Behavior | Status (PASS/FAIL) |
| :--- | :--- | :--- | :---: |
| `tb/programs/sample_branch.s` | Loop branch (`BNE`) | `mem[4] == 15` | |
| `tb/programs/p2_...` | Exception inside branch shadow | No wrong-path retirement | |

**Static (Always Not-Taken) vs. Dynamic (2-Bit Predictor) Comparison:**

| Benchmark | Predictor Type | Total Cycles | Retired Instrs | CPI | Misprediction Rate (%) |
| :--- | :--- | :---: | :---: | :---: | :---: |
| | Static Not-Taken | | | | |
| | Dynamic 2-Bit + BTB | | | | |

* Waveform screenshot placeholder(s):
  * `![Phase 2 Branch Prediction & Exceptions Waveform](../figures/p2_branch_exception.png)`
  * *Caption:*

---

### 2.3 Explicit AI Usage (Phase 2)
* **Tool(s) Used:**
* **Prompts / Questions Asked:**
* **AI Output Summary:**
* **Verification & Corrections:**

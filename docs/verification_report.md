# Report 1 — Verification Summary
## RV32I Verification Report

| Metric                  | Value          |
| :---------------------- | :------------- |
| **Simulation**          | PASS           |
| **Assertions**          | 16 / 16 passed |
| **Assertion failures**  | 0              |
| **Functional coverage** | 7 / 12         |

## Assertion Details
| ID   | Assertion                                    | Evaluations | Triggered | Failures | Status |
| :--- | :------------------------------------------- | ----------: | --------: | -------: | :----- |
| `A1` | Invalid instruction side effects             |         136 |       106 |        0 | PASS   |
| `A2` | x0 protection                                |         136 |        69 |        0 | PASS   |
| `A3` | ALU operand selection                        |         136 |       119 |        0 | PASS   |
| `B1` | Forwarding priority (EX/MEM > MEM/WB)        |         136 |         0 |        0 | PASS   |
| `B2` | No forwarding for x0                         |         136 |        62 |        0 | PASS   |
| `B3` | Load-use stall                               |         136 |         1 |        0 | PASS   |
| `C1` | Flushed instruction no reg write             |         136 |         0 |        0 | PASS   |
| `C2` | Signed branch comparisons (BLT/BGE)          |         136 |         0 |        0 | PASS   |
| `C3` | Unsigned branch comparisons (BLTU/BGEU)      |         136 |         0 |        0 | PASS   |
| `C4` | BHT 2-bit counter saturation                 |         136 |         0 |        0 | PASS   |
| `C5` | Branch predictor update matches outcome      |         136 |         0 |        0 | PASS   |
| `C6` | Younger instructions flushed after exception |         136 |         0 |        0 | PASS   |
| `D1` | Cache hit returns correct data               |         272 |        30 |        0 | PASS   |
| `D2` | Cache miss initiates refill/writeback        |         272 |        11 |        0 | PASS   |
| `D3` | Cache replacement follows LRU                |         272 |         0 |        0 | PASS   |
| `D4` | TLB hit returns correct translation          |         272 |        45 |        0 | PASS   |

## Functional coverage details
| ID     | Scenario             | Hits | Status |
| :----- | :------------------- | ---: | :----- |
| `B_C1` | EX/MEM forwarding    |    0 | MISS   |
| `B_C2` | MEM/WB forwarding    |    1 | HIT    |
| `B_C3` | Load-use stall       |    1 | HIT    |
| `C_C1` | Branch taken         |    0 | MISS   |
| `C_C2` | Branch not-taken     |    0 | MISS   |
| `C_C3` | Branch misprediction |    0 | MISS   |
| `C_C4` | Exception/trap       |    0 | MISS   |
| `D_C1` | Cache hit            |   34 | HIT    |
| `D_C2` | Cache miss           |   11 | HIT    |
| `D_C3` | Cache replacement    |   44 | HIT    |
| `D_C4` | TLB hit              |   45 | HIT    |
| `D_C5` | TLB miss             |   10 | HIT    |

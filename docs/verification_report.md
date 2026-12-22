# Report 1 — Verification Summary
## RV32I Verification Report

| Metric                  | Value          |
| :---------------------- | :------------- |
| **Simulation**          | PASS           |
| **Assertions**          | 16 / 16 passed |
| **Assertion failures**  | 0              |
| **Functional coverage** | 12 / 12        |

## Assertion Details
| ID   | Assertion                                    | Evaluations | Triggered | Failures | Status |
| :--- | :------------------------------------------- | ----------: | --------: | -------: | :----- |
| `A1` | Invalid instruction side effects             |         781 |       631 |        0 | PASS   |
| `A2` | x0 protection                                |         781 |       606 |        0 | PASS   |
| `A3` | ALU operand selection                        |         781 |       619 |        0 | PASS   |
| `B1` | Forwarding priority (EX/MEM > MEM/WB)        |         781 |         3 |        0 | PASS   |
| `B2` | No forwarding for x0                         |         781 |       424 |        0 | PASS   |
| `B3` | Load-use stall                               |         781 |        15 |        0 | PASS   |
| `C1` | Flushed instruction no reg write             |         781 |         1 |        0 | PASS   |
| `C2` | Signed branch comparisons (BLT/BGE)          |         781 |        26 |        0 | PASS   |
| `C3` | Unsigned branch comparisons (BLTU/BGEU)      |         781 |        11 |        0 | PASS   |
| `C4` | BHT 2-bit counter saturation                 |         781 |         2 |        0 | PASS   |
| `C5` | Branch predictor update matches outcome      |         781 |        16 |        0 | PASS   |
| `C6` | Younger instructions flushed after exception |         781 |         1 |        0 | PASS   |
| `D1` | Cache hit returns correct data               |        1562 |       160 |        0 | PASS   |
| `D2` | Cache miss initiates refill/writeback        |        1562 |        57 |        0 | PASS   |
| `D3` | Cache replacement follows LRU                |        1562 |         4 |        0 | PASS   |
| `D4` | TLB hit returns correct translation          |        1562 |       222 |        0 | PASS   |

## Functional coverage details
| ID     | Scenario             | Hits | Status |
| :----- | :------------------- | ---: | :----- |
| `B_C1` | EX/MEM forwarding    |   58 | HIT    |
| `B_C2` | MEM/WB forwarding    |    6 | HIT    |
| `B_C3` | Load-use stall       |    1 | HIT    |
| `C_C1` | Branch taken         |   11 | HIT    |
| `C_C2` | Branch not-taken     |    5 | HIT    |
| `C_C3` | Branch misprediction |    9 | HIT    |
| `C_C4` | Exception/trap       |    1 | HIT    |
| `D_C1` | Cache hit            |  163 | HIT    |
| `D_C2` | Cache miss           |   59 | HIT    |
| `D_C3` | Cache replacement    |  228 | HIT    |
| `D_C4` | TLB hit              |  222 | HIT    |
| `D_C5` | TLB miss             |   55 | HIT    |

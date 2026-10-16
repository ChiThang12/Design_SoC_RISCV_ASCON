# H3 SRAM Liberty/LEF pin and geometry audit

- UTC: 2026-10-15T00:51:41Z
- PDK root: `/home/thangdtc.23ce/synthesis_cnx_vku/LIBS`
- Scope: max/min Liberty signal interface and LEF pin/RECT presence

| Macro | Expected interface | Liberty max/min | LEF pins/directions/geometry | SIZE | memory() metadata | Result |
| --- | --- | --- | --- | --- | --- | --- |
| `MEM1_256X32` | 1P A[8] D/Q[32] CK/CE/WE | yes | yes | yes | match | **PASS** |
| `MEM2_512X32` | 2P A1/A2[9] D/Q[32] CK/CE/WE | yes | yes | yes | WARN declares 10, bus 9 | **PASS WITH WARNING** |
| `MEM2_1024X32` | 2P A1/A2[10] D/Q[32] CK/CE/WE | yes | yes | yes | match | **PASS** |
| `MEM2_4096X32` | 2P A1/A2[12] D/Q[32] CK/CE/WE | yes | yes | yes | WARN declares 10, bus 12 | **PASS WITH WARNING** |

**Overall: PASS WITH PDK METADATA WARNINGS.** Signal buses, directions and
LEF geometry agree, but some Liberty `memory().address_width` fields do
not match their actual ADDRESS bus. Do not edit vendor files; record this
limitation and confirm tool import/macro pin binding in Genus and Innovus.

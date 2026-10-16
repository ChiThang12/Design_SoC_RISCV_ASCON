# H3 SRAM collateral audit

- UTC: 2026-10-14T03:14:10Z
- PDK root: `/home/thangdtc.23ce/synthesis_cnx_vku/LIBS`

| Macro | max Liberty | min Liberty | LEF | logical cell | LEF macro | Result |
| --- | --- | --- | --- | --- | --- | --- |
| `MEM1_256X32` | yes | yes | yes | yes | yes | **PASS** |
| `MEM2_1024X32` | yes | yes | yes | yes | yes | **PASS** |
| `MEM2_4096X32` | yes | yes | yes | yes | yes | **PASS** |

The audit establishes file/name consistency only. Pin timing, power arcs,
LEF geometry and post-route extraction remain separate Phase-1/5B checks.

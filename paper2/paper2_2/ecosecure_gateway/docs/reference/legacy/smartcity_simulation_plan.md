# H3 Smart-City Simulation Plan

H3 duoc dong goi lai thanh ung dung:

**Green Secure Edge Gateway for Smart-City Monitoring using Multi-Context ASCON FPGA SoC**

Laptop/host sau nay dong vai tro dashboard va traffic generator. FPGA/RTL dong vai tro secure edge gateway. Truoc khi dua len FPGA, buoc hien tai la chung minh RTL bang simulation:

- ASCON giu duoc nhieu security context doc lap.
- Doi cam bien/session bang `CONTEXT_SEL` re hon reload full key/nonce/state.
- Dual-core coherent SoC van hoat dong dung khi H3 chay tren nen MESI/DCache/snoop.
- Benchmark co metric ro de bien thanh bang so sanh xanh: cycles, MMIO writes, throughput, context overhead, energy proxy.

## Smart-City Workload Mapping

| Context | Cam bien do thi | Du lieu mo phong | Y nghia |
| ---: | --- | --- | --- |
| 0 | Air quality node | PM2.5, CO2, temperature, humidity | Goi nho, gui lien tuc |
| 1 | Parking node | slot id, occupied/free, timestamp | Goi nho, doi session thuong xuyen |
| 2 | Water node | pH, turbidity, water level | Goi dinh ky, yeu cau integrity |
| 3 | Street-light node | power, dim level, fault flag | Lenh dieu khien can xac thuc |

Prototype hien tai da co 2 context. Trong bao cao/demo co the trinh bay 2 context nhu ban FPGA dau tien, va dat 4 context la huong mo rong truc tiep.

## Simulation Cases

| Case | File hex | Muc tieu | Output can lay |
| --- | --- | --- | --- |
| Functional isolation | `test_dualcore_h3_context.hex` | CPU0 dung context 0, CPU1 dung context 1, switch-back verify | PASS, cycles, DCache counters, peer snoop, C2C forward |
| Context benchmark | `test_dualcore_h3_benchmark.hex` | Do active crypto latency va context switch interval | active cycles, throughput, MMIO switch cycles, RTL select latency |

## Baselines Can So Sanh

| Baseline | Cach tinh hien tai | Ly do |
| --- | --- | --- |
| Software ASCON | Chua do trong H3 package | Dung de mo rong khi can benchmark CPU-only |
| Single-context HW reload | `12 MMIO writes x 36 cycles = 432 cycles` | Lower-bound khi khong co CRF |
| H3 multi-context | `1 CONTEXT_SEL write = 36 cycles` | Thiet ke hien tai |
| H3 + DMA fair | `DMA fair cycles + 36 cycles` | Bang headline cong bang |

## Energy Proxy

Chua co power analysis ASIC, nen dung energy proxy minh bach:

```text
GreenCost = active_cycles
          + 8 * mmio_writes
          + 2 * dcache_requests
          + 4 * context_reload_events
```

Gia tri nay khong thay the Watt/Joule that, nhung phu hop de so sanh tuong doi truoc FPGA:

- reload full context co nhieu MMIO writes hon
- multi-context giam thoi gian active khi doi sensor/session
- DCache request count cho thay traffic he thong

## Pass Criteria

- Functional test phai PASS.
- Benchmark test phai PASS.
- `context switch interval = 36 cycles` phai duoc log lai.
- `RTL select latency = 1 cycle` phai duoc log lai.
- Bang fair comparison phai dung `DMA fair cycles + context overhead`, khong dung diagnostic end-to-end 8B lam headline.

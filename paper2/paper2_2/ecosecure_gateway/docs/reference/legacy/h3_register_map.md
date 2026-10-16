# H3 Register Map Delta

H3 keeps the existing ASCON register map and adds one context-selection register.

| Offset | Name | Width | Description |
| ---: | --- | ---: | --- |
| `0x008` | `CONTEXT_SEL` | 1 bit | Selects the active context bank. Current valid values are `0` and `1`. |

## Firmware usage

```c
ascon_select_context(0u);
ascon_set_key(...);
ascon_set_nonce(...);
ascon_set_ptext(...);
ascon_core_start();
ascon_wait_core_done();

ascon_select_context(1u);
ascon_set_key(...);
ascon_set_nonce(...);
ascon_set_ptext(...);
ascon_core_start();
ascon_wait_core_done();

ascon_select_context(0u);
ascon_get_ctext(&ct0, &ct1);
```

## Context-banked registers

These registers are stored per context:

- `MODE`
- `DATA_LEN`
- `KEY_0..KEY_3`
- `NONCE_0..NONCE_3`
- `PTEXT_0..PTEXT_3` (one 128-bit Ascon-AEAD128 block)
- `CTEXT_0..CTEXT_3` (one 128-bit CPU-direct result block)
- `TAG_0..TAG_3`
- `TAG_IN_0..TAG_IN_3`
- `AD_ADDR`
- `AD_LEN`
- `AD_DATA_0..AD_DATA_1`

## Global registers

These registers are not banked:

- `STATUS`
- `CTRL`
- DMA address/length/control registers
- `IRQ_*`
- identification/version registers

Reason: these are global accelerator/DMA control registers. H3 currently proves multi-context storage for core-facing ASCON state. A future multi-tenant DMA scheduler can add a separate DMA context queue if needed.

## Smart-city meaning

Each sensor/session can keep its own key, nonce, plaintext/ciphertext window, and tag state. The host or firmware switches sessions by writing `CONTEXT_SEL` instead of reloading the full context state.

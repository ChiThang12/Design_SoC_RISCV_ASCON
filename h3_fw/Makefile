RISCV_PREFIX ?= riscv64-unknown-elf-
CC           := $(RISCV_PREFIX)gcc
OBJCOPY      := $(RISCV_PREFIX)objcopy
OBJDUMP      := $(RISCV_PREFIX)objdump

BUILD        := build
CFLAGS       := -march=rv32im_zicsr -mabi=ilp32 -mcmodel=medlow -mno-relax \
                -ffreestanding -fno-builtin -fno-stack-protector \
                -ffunction-sections -fdata-sections -Os -Wall -Wextra
CPPFLAGS     ?=
LDFLAGS      := -march=rv32im_zicsr -mabi=ilp32 -nostdlib -nostartfiles \
                -Wl,-T,linker.ld -Wl,--gc-sections -Wl,-Map,$(BUILD)/h3_gateway.map

ELF          := $(BUILD)/h3_gateway.elf
HEX          := $(BUILD)/h3_gateway.hex
DIS          := $(BUILD)/h3_gateway.dis

.PHONY: all clean

all: $(HEX) $(DIS)

$(BUILD):
	mkdir -p $@

$(ELF): start.S h3_gateway.c linker.ld | $(BUILD)
	$(CC) $(CPPFLAGS) $(CFLAGS) $(LDFLAGS) -o $@ start.S h3_gateway.c

$(HEX): $(ELF)
	$(OBJCOPY) -O verilog --verilog-data-width=4 $< $@

$(DIS): $(ELF)
	$(OBJDUMP) -D $< > $@

clean:
	rm -rf $(BUILD)

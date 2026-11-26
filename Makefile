# Bare-metal firmware for TM4C123GH6PM (EK-TM4C123GXL)
# Toolchain: arm-none-eabi-gcc, flash with lm4flash, debug with OpenOCD + gdb

TARGET := firmware

# --- Toolchain ---------------------------------------------------------------
# Override with `make TOOLCHAIN_DIR=/path/to/bin` (trailing bin/ dir, no slash).
# If unset, prefer the newest Arm GNU Toolchain installed by
# `brew install --cask gcc-arm-embedded` (it is not added to PATH), otherwise
# use whatever arm-none-eabi-gcc is on PATH.
TOOLCHAIN_DIR ?= $(lastword $(sort $(wildcard /Applications/ArmGNUToolchain/*/arm-none-eabi/bin)))
CROSS := $(if $(TOOLCHAIN_DIR),$(TOOLCHAIN_DIR)/)arm-none-eabi-

CC      := $(CROSS)gcc
OBJCOPY := $(CROSS)objcopy
SIZE    := $(CROSS)size
GDB     := $(CROSS)gdb

# --- Debug -------------------------------------------------------------------
# The Launchpad's on-board Stellaris ICDI probe. `make gdb-server` runs OpenOCD
# on :3333, or lmicdi (from lm4tools) on :7777 with GDB_SERVER=lmicdi.
GDB_SERVER ?= openocd
OPENOCD_CFG := board/ti_ek-tm4c123gxl.cfg

# --- Sources / outputs -------------------------------------------------------
# device/startup_TM4C123.c – CMSIS-style startup (vector table + reset handler)
# device/system_TM4C123.c – SystemInit / SystemCoreClock (PLL, FPU)
SOURCES := $(wildcard src/*.c) \
           device/startup_TM4C123.c \
           device/system_TM4C123.c

BUILD   := build
OBJ_DIR := $(BUILD)/obj
BIN_DIR := $(BUILD)/bin

OBJECTS := $(SOURCES:%.c=$(OBJ_DIR)/%.o)
DEPS    := $(OBJECTS:.o=.d)

AXF := $(BIN_DIR)/$(TARGET).axf
BIN := $(BIN_DIR)/$(TARGET).bin
MAP := $(BIN_DIR)/$(TARGET).map

# --- Flags -------------------------------------------------------------------
MCU_FLAGS := -mcpu=cortex-m4 -mthumb -mfpu=fpv4-sp-d16 -mfloat-abi=hard
DEFINES   := -DTM4C123GH6PM

CFLAGS  := $(MCU_FLAGS) -std=gnu11 -Wall -Wextra -Werror \
           -ffunction-sections -fdata-sections -MMD -MP \
           -Isrc \
           -isystem device -isystem device/cmsis_core \
           $(DEFINES) -Og -g
LDFLAGS := $(MCU_FLAGS) -nostartfiles -T linker.ld \
           -Wl,--gc-sections -Wl,-Map=$(MAP)

# C library: toolchains that bundle newlib (Arm GNU Toolchain, Debian/Arch
# packages) ship nosys.specs; link newlib-nano with stubbed syscalls. Homebrew's
# arm-none-eabi-gcc formula has no C library, so fall back to a freestanding
# build (compiler-provided headers, libgcc only) — fine until you call libc.
ifeq ($(shell $(CC) -print-file-name=nosys.specs 2>/dev/null),nosys.specs)
LIBC    := none (freestanding)
CFLAGS  += -ffreestanding
LDFLAGS += -nostdlib -lgcc
else
LIBC    := newlib-nano
LDFLAGS += -specs=nano.specs -specs=nosys.specs
endif

# --- Targets -----------------------------------------------------------------
.PHONY: all flash gdb-server debug size info format format-check hooks clean

all: $(BIN)

$(OBJ_DIR)/%.o: %.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

$(AXF): $(OBJECTS) linker.ld
	@mkdir -p $(dir $@)
	$(CC) $(LDFLAGS) $(OBJECTS) -o $@
	@$(SIZE) $@

$(BIN): $(AXF)
	$(OBJCOPY) -O binary $< $@

flash: $(BIN)
ifeq ($(OS),Windows_NT)
	LMFlash -q ek-tm4c123gxl -r $(BIN)
else
	lm4flash $(BIN)
endif

# Start a standalone gdb server (e.g. to attach from another tool).
gdb-server:
ifeq ($(GDB_SERVER),lmicdi)
	lmicdi
else
	openocd -f $(OPENOCD_CFG)
endif

# Flash with lm4flash, then debug and stop at main. OpenOCD's flash algorithm
# times out on the ICDI probe, so gdb doesn't `load`; it spawns OpenOCD over a
# pipe (no separate gdb-server needed), and OpenOCD exits with gdb.
debug: flash
	$(GDB) $(AXF) \
		-ex 'target extended-remote | openocd -c "gdb_port pipe" -f $(OPENOCD_CFG)' \
		-ex 'monitor reset halt' \
		-ex 'break main' \
		-ex 'continue'

size: $(AXF)
	@$(SIZE) $(AXF)

info:
	@echo "compiler: $(shell command -v $(CC) || echo '$(CC) (not found)')"
	@echo "version:  $(shell $(CC) -dumpversion 2>/dev/null)"
	@echo "libc:     $(LIBC)"

format:
	@clang-format -i $(shell find src -name '*.c' -o -name '*.h')

format-check:
	@clang-format --dry-run --Werror $(shell find src -name '*.c' -o -name '*.h')

hooks:
	@git config core.hooksPath tools/githooks
	@echo "git hooks enabled (tools/githooks)"

clean:
	@rm -rf $(BUILD)

-include $(DEPS)

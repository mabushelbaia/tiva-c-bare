# Bare-metal firmware for TM4C123GH6PM (EK-TM4C123GXL)
# Toolchain: arm-none-eabi-gcc, flash with lm4flash

TARGET := blinky

CC      := arm-none-eabi-gcc
OBJCOPY := arm-none-eabi-objcopy
SIZE    := arm-none-eabi-size

# device/startup_TM4C123.c – CMSIS-style startup (vector table + reset handler)
# device/system_TM4C123.c – SystemInit / SystemCoreClock (PLL, FPU)
SOURCES := src/main.c \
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

MCU_FLAGS := -mcpu=cortex-m4 -mthumb -mfpu=fpv4-sp-d16 -mfloat-abi=hard
DEFINES   := -DTM4C123GH6PM

CFLAGS  := $(MCU_FLAGS) -std=gnu11 -Wall -Wextra -Werror \
           -ffunction-sections -fdata-sections -MMD -MP \
           -Isrc \
           -isystem device -isystem device/cmsis_core \
           $(DEFINES) -Og -g
LDFLAGS := $(MCU_FLAGS) -nostartfiles -specs=nosys.specs -T linker.ld \
           -Wl,--gc-sections -Wl,-Map=$(MAP)

.PHONY: all flash size format format-check clean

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

size: $(AXF)
	@$(SIZE) $(AXF)

format:
	@clang-format -i $(shell find src -name '*.c' -o -name '*.h')

format-check:
	@clang-format --dry-run --Werror $(shell find src -name '*.c' -o -name '*.h')

clean:
	@rm -rf $(BUILD)

-include $(DEPS)

SOFTWARE_DIR := ..
CMSIS_DIR    := $(SOFTWARE_DIR)/cmsis
CORE_DIR     := $(CMSIS_DIR)/CMSIS/Include
DEVICE_DIR   := $(CMSIS_DIR)/Device/ARM/CM3DS
STARTUP_DIR  := $(DEVICE_DIR)/Source/GCC

CC      := arm-none-eabi-gcc
OBJDUMP := arm-none-eabi-objdump
OBJCOPY := arm-none-eabi-objcopy
TARGET  := cm3_voice_recorder

CFLAGS := -g -O2 -mthumb -mcpu=cortex-m3 --specs=nosys.specs --specs=nano.specs
CFLAGS += -ffunction-sections -fdata-sections -D__STARTUP_CLEAR_BSS -DCORTEX_M3
CFLAGS += -D__STACK_SIZE=0x400 -D__HEAP_SIZE=0x400
CFLAGS += -I$(DEVICE_DIR)/Include -I$(CORE_DIR) -I$(SOFTWARE_DIR)/common/retarget
LDFLAGS := -T cm3_voice_recorder.ld -Wl,--gc-sections -Wl,-Map=$(TARGET).map

SRCS := voice_recorder.c
SRCS += $(SOFTWARE_DIR)/common/retarget/retarget.c
SRCS += $(SOFTWARE_DIR)/common/retarget/uart_stdout.c
SRCS += system_cm3_voice.c
SRCS += $(STARTUP_DIR)/startup_CM3DS.s

.PHONY: all clean

all: $(TARGET).hex $(TARGET).bin $(TARGET).lst

$(TARGET).elf: $(SRCS) cm3_voice_recorder.ld makefile
	$(CC) $(CFLAGS) $(SRCS) $(LDFLAGS) -o $@

$(TARGET).hex: $(TARGET).elf
	$(OBJCOPY) -S $< -O verilog $@

$(TARGET).bin: $(TARGET).elf
	$(OBJCOPY) -S $< -O binary $@

$(TARGET).lst: $(TARGET).elf
	$(OBJDUMP) -S $< > $@

clean:
	$(RM) $(TARGET).elf $(TARGET).hex $(TARGET).bin $(TARGET).lst $(TARGET).map

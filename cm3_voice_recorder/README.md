# CM3 Voice Recorder SoC

This Quartus project targets the DE10-Lite MAX 10 board and adds a simple
recording pipeline around the existing Cortex-M3 DesignStart subsystem. The
board 50 MHz clock is divided to a 12.5 MHz SoC clock for timing closure on
the DE10-Lite MAX 10 device.

## GPIO Wiring

| Signal | DE10-Lite pin name |
| --- | --- |
| SWDCLK | GPIO[0] |
| SWDIO | GPIO[6] |
| UART0 TX | GPIO[1] |
| UART0 RX | GPIO[3] |
| INMP441 SCK/BCLK | GPIO[8] |
| INMP441 WS/LRCLK | GPIO[9] |
| INMP441 SD | GPIO[10] |
| SPI Flash SCLK | GPIO[11] |
| SPI Flash CS# | GPIO[12] |
| SPI Flash MOSI/DI | GPIO[13] |
| SPI Flash MISO/DO | GPIO[14] |

## APB Map

| Base | Peripheral |
| --- | --- |
| 0x4000_4000 | UART0 |
| 0x4000_8000 | I2S microphone capture |
| 0x4000_9000 | IMA-ADPCM encoder with compressed-block FIFO |
| 0x4000_A000 | SPI flash master |
| 0x4000_B000 | Audio capture DMA buffer control |

## AHB Capture Window

| Base | Size | Purpose |
| --- | --- | --- |
| 0x2001_0000 | 64 KB | DMA-style captured ADPCM byte window |

The current hardware data path is `INMP441 -> I2S capture -> IMA-ADPCM encoder
-> capture DMA buffer window`. CPU firmware no longer reads ADPCM bytes from
the encoder FIFO during capture. Instead, hardware streams 256-byte ADPCM
blocks into a dedicated memory window at `0x2001_0000`, and firmware in
`../software/cm3_voice_recorder` reads buffered blocks from that window after
capture, wraps the result with a WAV header, and writes the file to an
external W25Q-compatible SPI flash.

This implementation preserves the scheme-3 software flow while using an
internal 64 KB capture buffer as the storage backend. The next hardware step to
match the final target architecture is to swap this backend for a board-level
SDRAM controller without changing the firmware-side capture flow.

The default clip length is 1 second so the supplied RTL simulation can finish
in reasonable time; increase `RECORD_SECONDS` in
`software/cm3_voice_recorder/voice_recorder.c` if you want a longer recording
on hardware.

## Build And Simulate

Run peripheral-level functional verification of the added I2S / ADPCM / SPI
modules:

```tcl
cd sim
vsim -do run_voice_peripherals.do
```

Generate the SRAM preload image for SoC simulation from the Keil-produced
binary:

```powershell
cd sim
powershell -ExecutionPolicy Bypass -File .\gen_image_hex.ps1
```

Run a smoke simulation of the original `minimum_top` SoC with the firmware
preloaded into SRAM:

```tcl
cd sim
vsim -do run_soc_smoke.do
```

Run Quartus synthesis from this directory:

```powershell
D:\intelFPGA\18.0\quartus\bin64\quartus_sh.exe --flow compile cm3_voice_recorder
```

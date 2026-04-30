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
| 0x4000_C000 | KEY0 stop-button status |

## AHB Capture Window

| Base | Size | Purpose |
| --- | --- | --- |
| 0x2001_0000 | 8 MB | DMA-style captured ADPCM byte window |

The current hardware data path is `INMP441 -> I2S capture -> IMA-ADPCM encoder
-> capture DMA buffer window`. CPU firmware no longer reads ADPCM bytes from
the encoder FIFO during capture. Instead, hardware streams 256-byte ADPCM
blocks into a dedicated memory window at `0x2001_0000`, and firmware in
`../software/cm3_voice_recorder` reads buffered blocks from that window after
capture, wraps the result with a WAV header, and writes the file to an
external W25Q-compatible SPI flash.

This implementation preserves the scheme-3 software flow while using an
8 MB board-SDRAM capture window as the storage backend. The default firmware
capture limit is 10 minutes at 16 kHz IMA-ADPCM, which produces about 4.87 MB
of WAV data including the header.

The default UART export baud rate is 230400. Use the same baud rate in
`receive_wav_matlab.m` and in any serial terminal used for raw WAV capture.
At 230400 baud the 10-minute WAV stream takes about 3.5 minutes to transfer
after recording and flash writeback complete.

Pressing and releasing KEY1 resets the SoC and starts a new capture. KEY0 is
sampled by firmware through the APB button register; pressing KEY0 during
capture stops recording early, then firmware packages only the captured blocks
into flash and exports that WAV over UART.

For full SoC simulation, build the firmware with `SIM_SHORT_RECORD` so the
test completes quickly. Hardware builds use `RECORD_SECONDS = 600` in
`software/cm3_voice_recorder/voice_recorder.c`.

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

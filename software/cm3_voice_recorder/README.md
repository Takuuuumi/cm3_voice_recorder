# Voice Recorder Firmware

`voice_recorder.c` records mono samples from the APB I2S FIFO, sends them to
the APB IMA-ADPCM hardware encoder, creates a WAV header, and stores the result
in external SPI flash.

Open `cm3_voice_recorder.uvprojx` with Keil uVision5, or build it from this
directory:

```powershell
& 'D:\Keil_v5\UV4\UV4.exe' -b 'cm3_voice_recorder.uvprojx' -t 'cm3_voice_recorder' -j0 -o 'keil_build.log'
```

The Keil build writes `mps2\cm3_voice_recorder.axf` and
`mps2\cm3_voice_recorder.hex`. A raw binary can be regenerated with:

```powershell
& 'D:\Keil_v5\ARM\ARMCC\bin\fromelf.exe' '.\mps2\cm3_voice_recorder.axf' --bin -o 'cm3_voice_recorder.bin'
```

If an ARM GCC toolchain is installed, the legacy Makefile can also be used:

```powershell
make
```

The default capture length is controlled by `RECORD_SECONDS` in
`voice_recorder.c`.

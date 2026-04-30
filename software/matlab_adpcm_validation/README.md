# MATLAB ADPCM Validation

This directory contains a software-only validation flow for the recording project.

It uses MATLAB to:

- read `C:\Users\takuumi\Desktop\xiaofang.wav`
- convert it to mono `16 kHz` PCM
- encode it as `IMA-ADPCM` using the same profile as the FPGA design
- write a standard `IMA-ADPCM WAV`
- decode the ADPCM stream back to PCM
- write a playable decoded WAV
- generate a text report and a waveform comparison plot

Project-aligned parameters:

- sample rate: `16000 Hz`
- channel count: `1`
- block align: `256 bytes`
- samples per block: `505`

Run:

```powershell
& 'D:\MATLAB\R2023b\bin\matlab.exe' -batch "cd('D:/soc/w8/task11r22_smt/task11r22/software/matlab_adpcm_validation'); run('run_xiaofang_validation.m')"
```

Outputs are written into `results/`.

Hardware/software compare:

```powershell
& 'D:\MATLAB\R2023b\bin\matlab.exe' -batch "cd('D:/soc/w8/task11r22_smt/task11r22/software/matlab_adpcm_validation'); run('run_hw_sw_compare.m')"
```

This compares:

- the software reference encoder
- an RTL-mirrored encoder model based on `apb_adpcm_ima.v`
- the short testbench vector used in `tb_voice_peripherals.v`

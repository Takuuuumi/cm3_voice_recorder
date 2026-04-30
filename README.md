# CM3 Voice Recorder SoC

本项目基于 DE10-Lite FPGA 开发板，实现了一个 Cortex-M3 控制的语音采集、压缩、缓存、存储与导出系统。

系统支持：

- INMP441 I2S 麦克风音频采集
- IMA-ADPCM 音频压缩
- 板载 SDRAM 缓存录音数据
- SPI Flash 存储 WAV 文件
- UART 导出 WAV 到 PC
- MATLAB 自动接收并保存 WAV
- KEY1 复位后开始录音
- KEY0 可提前停止录音
- 最大录音时间 10 分钟

## 项目目录结构

```text
task11r22/
├── cm3_voice_recorder/              # FPGA/RTL/仿真/Matlab 主工程
│   ├── cm3_voice_recorder.qsf       # Quartus 工程文件
│   ├── fpga/                        # DE10-Lite 顶层与管脚相关文件
│   ├── rtl/                         # Verilog RTL 源码
│   ├── sim/                         # QuestaSim 仿真脚本
│   ├── tb/                          # Testbench 文件
│   ├── output_files/                # Quartus 编译输出
│   └── receive_wav_matlab.m         # MATLAB 串口接收 WAV 脚本
│
├── software/                        # Cortex-M3 软件工程源码
│   ├── cm3_voice_recorder/
│   │   └── voice_recorder.c         # 主录音程序
│   └── common/
│       └── retarget/
│           └── uart_stdout.c        # UART printf / 波特率配置

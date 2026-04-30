clear;
clc;

scriptDir = fileparts(mfilename('fullpath'));
outDir = fullfile(scriptDir, 'results');
if ~exist(outDir, 'dir')
    mkdir(outDir);
end

inputFile = 'C:\Users\takuumi\Desktop\xiaofang.wav';
targetFs = 16000;
blockAlign = 256;
hardwareSeconds = 1;

[raw, inFs] = audioread(inputFile);
if size(raw, 2) > 1
    raw = mean(raw, 2);
end
if inFs ~= targetFs
    tIn = (0:numel(raw) - 1)' ./ double(inFs);
    tOut = (0:1 / double(targetFs):tIn(end))';
    raw = interp1(tIn, raw, tOut, 'linear');
end

raw = max(min(raw, 0.999969482421875), -1.0);
pcm = int16(round(raw * 32767));
hwSampleCount = min(numel(pcm), targetFs * hardwareSeconds);
hwPcm = pcm(1:hwSampleCount);

[swFull, swFullMeta] = ima_adpcm_encode_blocked(pcm, blockAlign);
[rtlFull, rtlFullMeta] = ima_adpcm_encode_rtl_model(pcm, blockAlign);
[swHw, swHwMeta] = ima_adpcm_encode_blocked(hwPcm, blockAlign);
[rtlHw, rtlHwMeta] = ima_adpcm_encode_rtl_model(hwPcm, blockAlign);

rtlFullWavPath = fullfile(outDir, 'xiaofang_rtl_model_ima_adpcm.wav');
write_ima_adpcm_wav(rtlFullWavPath, rtlFull, targetFs, numel(pcm), blockAlign);
rtlFullDecoded = ima_adpcm_decode_blocked(rtlFull, blockAlign, numel(pcm));
rtlFullDecodedPath = fullfile(outDir, 'xiaofang_rtl_model_decoded.wav');
audiowrite(rtlFullDecodedPath, double(rtlFullDecoded) / 32768, targetFs, 'BitsPerSample', 16);

rtlHwWavPath = fullfile(outDir, 'xiaofang_hw_profile_1s_rtl_model_ima_adpcm.wav');
write_ima_adpcm_wav(rtlHwWavPath, rtlHw, targetFs, numel(hwPcm), blockAlign);
rtlHwDecoded = ima_adpcm_decode_blocked(rtlHw, blockAlign, numel(hwPcm));
rtlHwDecodedPath = fullfile(outDir, 'xiaofang_hw_profile_1s_rtl_model_decoded.wav');
audiowrite(rtlHwDecodedPath, double(rtlHwDecoded) / 32768, targetFs, 'BitsPerSample', 16);

swErr = double(pcm) - double(ima_adpcm_decode_blocked(swFull, blockAlign, numel(pcm)));
rtlErr = double(pcm) - double(rtlFullDecoded);
swSnrDb = 20 * log10(norm(double(pcm)) / max(norm(swErr), eps));
rtlSnrDb = 20 * log10(norm(double(pcm)) / max(norm(rtlErr), eps));

fullMismatch = find(swFull ~= rtlFull, 1, 'first');
hwMismatch = find(swHw ~= rtlHw, 1, 'first');

fullMatch = isequal(swFull, rtlFull);
hwMatch = isequal(swHw, rtlHw);

tbPcm = int16(ones(9, 1) * hex2dec('1000'));
[tbSw, ~] = ima_adpcm_encode_blocked(tbPcm, blockAlign);
tbExpected = uint8([hex2dec('00'); hex2dec('10'); hex2dec('00'); hex2dec('00'); hex2dec('00')]);
tbObserved = tbSw(1:5);
tbMatch = isequal(tbExpected, tbObserved);

reportPath = fullfile(outDir, 'hardware_software_compare.txt');
fid = fopen(reportPath, 'w');
if fid < 0
    error('Failed to open hardware/software compare report.');
end
cleanupObj = onCleanup(@() fclose(fid));

fprintf(fid, 'Hardware/Software ADPCM comparison\n');
fprintf(fid, 'Input file: %s\n', inputFile);
fprintf(fid, 'Target sample rate: %d Hz\n', targetFs);
fprintf(fid, 'Block align: %d bytes\n\n', blockAlign);

fprintf(fid, '[Full-file comparison]\n');
fprintf(fid, 'Samples: %d\n', numel(pcm));
fprintf(fid, 'Blocks : %d\n', swFullMeta.numBlocks);
fprintf(fid, 'SW bytes  : %d\n', numel(swFull));
fprintf(fid, 'RTL bytes : %d\n', numel(rtlFull));
fprintf(fid, 'Exact match: %s\n', string(fullMatch));
fprintf(fid, 'SW decoded SNR : %.3f dB\n', swSnrDb);
fprintf(fid, 'RTL decoded SNR: %.3f dB\n', rtlSnrDb);
if ~fullMatch
    fprintf(fid, 'First mismatch byte index: %d\n', fullMismatch);
    fprintf(fid, 'SW byte : 0x%02X\n', swFull(fullMismatch));
    fprintf(fid, 'RTL byte: 0x%02X\n', rtlFull(fullMismatch));
end

fprintf(fid, '\n[1-second hardware-profile comparison]\n');
fprintf(fid, 'Samples: %d\n', numel(hwPcm));
fprintf(fid, 'Blocks : %d\n', swHwMeta.numBlocks);
fprintf(fid, 'SW bytes  : %d\n', numel(swHw));
fprintf(fid, 'RTL bytes : %d\n', numel(rtlHw));
fprintf(fid, 'Exact match: %s\n', string(hwMatch));
if ~hwMatch
    fprintf(fid, 'First mismatch byte index: %d\n', hwMismatch);
    fprintf(fid, 'SW byte : 0x%02X\n', swHw(hwMismatch));
    fprintf(fid, 'RTL byte: 0x%02X\n', rtlHw(hwMismatch));
end

fprintf(fid, '\n[Testbench vector cross-check]\n');
fprintf(fid, 'PCM vector: 9 samples of 0x1000\n');
fprintf(fid, 'Expected first 5 bytes from tb_voice_peripherals.v: 00 10 00 00 00\n');
fprintf(fid, 'Observed first 5 bytes from MATLAB encoder      : %02X %02X %02X %02X %02X\n', ...
    tbObserved(1), tbObserved(2), tbObserved(3), tbObserved(4), tbObserved(5));
fprintf(fid, 'Exact match: %s\n', string(tbMatch));
fprintf(fid, '\nGenerated compare files:\n');
fprintf(fid, '  %s\n', rtlFullWavPath);
fprintf(fid, '  %s\n', rtlFullDecodedPath);
fprintf(fid, '  %s\n', rtlHwWavPath);
fprintf(fid, '  %s\n', rtlHwDecodedPath);

fprintf('Hardware/software comparison complete.\n');
fprintf('  Full-file exact match      : %s\n', string(fullMatch));
fprintf('  1-second profile match     : %s\n', string(hwMatch));
fprintf('  Testbench vector match     : %s\n', string(tbMatch));
fprintf('  SW decoded SNR             : %.3f dB\n', swSnrDb);
fprintf('  RTL decoded SNR            : %.3f dB\n', rtlSnrDb);
fprintf('  Report                     : %s\n', reportPath);

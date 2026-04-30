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
samplesPerBlock = ((blockAlign - 4) * 2) + 1;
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
pcmDouble = double(pcm) / 32768;

pcmPath = fullfile(outDir, 'xiaofang_mono_16k_pcm.wav');
audiowrite(pcmPath, pcmDouble, targetFs, 'BitsPerSample', 16);

[adpcmBytes, meta] = ima_adpcm_encode_blocked(pcm, blockAlign);
adpcmWavPath = fullfile(outDir, 'xiaofang_ima_adpcm.wav');
write_ima_adpcm_wav(adpcmWavPath, adpcmBytes, targetFs, numel(pcm), blockAlign);

decodedPcm = ima_adpcm_decode_blocked(adpcmBytes, blockAlign, numel(pcm));
decodedDouble = double(decodedPcm) / 32768;
decodedPath = fullfile(outDir, 'xiaofang_ima_decoded.wav');
audiowrite(decodedPath, decodedDouble, targetFs, 'BitsPerSample', 16);

hwSampleCount = min(numel(pcm), targetFs * hardwareSeconds);
hwPcm = pcm(1:hwSampleCount);
[hwAdpcmBytes, hwMeta] = ima_adpcm_encode_blocked(hwPcm, blockAlign);
hwAdpcmWavPath = fullfile(outDir, 'xiaofang_hw_profile_1s_ima_adpcm.wav');
write_ima_adpcm_wav(hwAdpcmWavPath, hwAdpcmBytes, targetFs, numel(hwPcm), blockAlign);
hwDecodedPcm = ima_adpcm_decode_blocked(hwAdpcmBytes, blockAlign, numel(hwPcm));
hwDecodedPath = fullfile(outDir, 'xiaofang_hw_profile_1s_decoded.wav');
audiowrite(hwDecodedPath, double(hwDecodedPcm) / 32768, targetFs, 'BitsPerSample', 16);

err = double(pcm) - double(decodedPcm);
snrDb = 20 * log10(norm(double(pcm)) / max(norm(err), eps));
mae = mean(abs(err));

imaReadOk = true;
imaReadMsg = '';
try
    [~, imaFs] = audioread(adpcmWavPath);
    if imaFs ~= targetFs
        imaReadOk = false;
        imaReadMsg = sprintf('MATLAB read sample rate mismatch: %d', imaFs);
    end
catch readErr
    imaReadOk = false;
    imaReadMsg = readErr.message;
end

plotCount = min(2000, numel(pcm));
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1100 700]);
t = (0:plotCount - 1) ./ targetFs;
subplot(3, 1, 1);
plot(t, double(pcm(1:plotCount)) / 32768, 'b');
grid on;
title('Original PCM');
xlabel('Time (s)');
ylabel('Amplitude');

subplot(3, 1, 2);
plot(t, double(decodedPcm(1:plotCount)) / 32768, 'r');
grid on;
title('Decoded PCM from IMA-ADPCM');
xlabel('Time (s)');
ylabel('Amplitude');

subplot(3, 1, 3);
plot(t, (double(pcm(1:plotCount)) - double(decodedPcm(1:plotCount))) / 32768, 'k');
grid on;
title('Reconstruction Error');
xlabel('Time (s)');
ylabel('Amplitude');

plotPath = fullfile(outDir, 'xiaofang_validation_plot.png');
exportgraphics(fig, plotPath, 'Resolution', 150);
close(fig);

reportPath = fullfile(outDir, 'validation_report.txt');
fid = fopen(reportPath, 'w');
if fid < 0
    error('Failed to open validation report for writing.');
end
cleanupObj = onCleanup(@() fclose(fid));

fprintf(fid, 'MATLAB software validation for xiaofang.wav\n');
fprintf(fid, 'Input file: %s\n', inputFile);
fprintf(fid, 'Original sample rate: %d Hz\n', inFs);
fprintf(fid, 'Target sample rate: %d Hz\n', targetFs);
fprintf(fid, 'Input samples after resample/mono: %d\n', numel(pcm));
fprintf(fid, 'IMA block align: %d bytes\n', blockAlign);
fprintf(fid, 'IMA samples per block: %d\n', samplesPerBlock);
fprintf(fid, 'Encoded blocks (full file): %d\n', meta.numBlocks);
fprintf(fid, 'PCM bytes (full file): %d\n', numel(pcm) * 2);
fprintf(fid, 'ADPCM bytes (full file): %d\n', numel(adpcmBytes));
fprintf(fid, 'Compression ratio (PCM/ADPCM): %.3f\n', (numel(pcm) * 2) / numel(adpcmBytes));
fprintf(fid, 'Decoded SNR: %.3f dB\n', snrDb);
fprintf(fid, 'Decoded MAE: %.3f LSB\n', mae);
fprintf(fid, 'IMA WAV re-read by MATLAB: %s\n', string(imaReadOk));
if ~imaReadOk
    fprintf(fid, 'IMA WAV read message: %s\n', imaReadMsg);
end
fprintf(fid, '\nGenerated files:\n');
fprintf(fid, '  %s\n', pcmPath);
fprintf(fid, '  %s\n', adpcmWavPath);
fprintf(fid, '  %s\n', decodedPath);
fprintf(fid, '  %s\n', hwAdpcmWavPath);
fprintf(fid, '  %s\n', hwDecodedPath);
fprintf(fid, '  %s\n', plotPath);

fprintf('Validation complete.\n');
fprintf('  Input file        : %s\n', inputFile);
fprintf('  Output directory  : %s\n', outDir);
fprintf('  Samples           : %d\n', numel(pcm));
fprintf('  ADPCM blocks      : %d\n', meta.numBlocks);
fprintf('  Compression ratio : %.3fx\n', (numel(pcm) * 2) / numel(adpcmBytes));
fprintf('  Decoded SNR       : %.3f dB\n', snrDb);
fprintf('  MATLAB re-read IMA WAV: %s\n', string(imaReadOk));
if ~imaReadOk
    fprintf('  IMA read message  : %s\n', imaReadMsg);
end

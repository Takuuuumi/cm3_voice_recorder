function write_ima_adpcm_wav(filename, adpcmBytes, sampleRate, totalSamples, blockAlign)
if nargin < 5
    blockAlign = 256;
end

adpcmBytes = uint8(adpcmBytes(:));
samplesPerBlock = ((blockAlign - 4) * 2) + 1;
byteRate = floor(sampleRate * blockAlign / samplesPerBlock);
dataBytes = numel(adpcmBytes);

fid = fopen(filename, 'w');
if fid < 0
    error('Failed to open %s for writing.', filename);
end

cleanupObj = onCleanup(@() fclose(fid));

fwrite(fid, uint8('RIFF'), 'uint8');
fwrite(fid, uint32(52 + dataBytes), 'uint32');
fwrite(fid, uint8('WAVE'), 'uint8');
fwrite(fid, uint8('fmt '), 'uint8');
fwrite(fid, uint32(20), 'uint32');
fwrite(fid, uint16(17), 'uint16');
fwrite(fid, uint16(1), 'uint16');
fwrite(fid, uint32(sampleRate), 'uint32');
fwrite(fid, uint32(byteRate), 'uint32');
fwrite(fid, uint16(blockAlign), 'uint16');
fwrite(fid, uint16(4), 'uint16');
fwrite(fid, uint16(2), 'uint16');
fwrite(fid, uint16(samplesPerBlock), 'uint16');
fwrite(fid, uint8('fact'), 'uint8');
fwrite(fid, uint32(4), 'uint32');
fwrite(fid, uint32(totalSamples), 'uint32');
fwrite(fid, uint8('data'), 'uint8');
fwrite(fid, uint32(dataBytes), 'uint32');
fwrite(fid, adpcmBytes, 'uint8');
end

function pcm = ima_adpcm_decode_blocked(adpcmBytes, blockAlign, totalSamples)
if nargin < 2
    blockAlign = 256;
end
if nargin < 3
    totalSamples = [];
end

adpcmBytes = uint8(adpcmBytes(:));
if mod(numel(adpcmBytes), blockAlign) ~= 0
    error('ADPCM byte stream length must be a multiple of blockAlign.');
end

samplesPerBlock = ((blockAlign - 4) * 2) + 1;
numBlocks = numel(adpcmBytes) / blockAlign;
pcm = zeros(numBlocks * samplesPerBlock, 1, 'int16');

stepTable = int32([ ...
    7 8 9 10 11 12 13 14 16 17 19 21 23 25 28 31 ...
    34 37 41 45 50 55 60 66 73 80 88 97 107 118 130 143 ...
    157 173 190 209 230 253 279 307 337 371 408 449 494 544 598 658 ...
    724 796 876 963 1060 1166 1282 1411 1552 1707 1878 2066 2272 2499 2749 3024 ...
    3327 3660 4026 4428 4871 5358 5894 6484 7132 7845 8630 9493 10442 11487 12635 13899 ...
    15289 16818 18500 20350 22385 24623 27086 29794 32767]);
indexTable = int32([-1 -1 -1 -1 2 4 6 8]);

dstPos = 1;

for blockIdx = 1:numBlocks
    base = (blockIdx - 1) * blockAlign + 1;
    predictor = int32(typecast(uint8(adpcmBytes(base:base + 1)), 'int16'));
    index = int32(adpcmBytes(base + 2));
    index = max(min(index, 88), 0);

    pcm(dstPos) = int16(predictor);
    dstPos = dstPos + 1;

    for bytePos = base + 4:base + blockAlign - 1
        currentByte = adpcmBytes(bytePos);
        for nibbleSel = 0:1
            if nibbleSel == 0
                code = int32(bitand(currentByte, 15));
            else
                code = int32(bitand(bitshift(currentByte, -4), 15));
            end

            step = stepTable(index + 1);
            delta = bitshift(step, -3);
            if bitand(code, 4) ~= 0
                delta = delta + step;
            end
            if bitand(code, 2) ~= 0
                delta = delta + bitshift(step, -1);
            end
            if bitand(code, 1) ~= 0
                delta = delta + bitshift(step, -2);
            end

            if bitand(code, 8) ~= 0
                predictor = predictor - delta;
            else
                predictor = predictor + delta;
            end
            predictor = max(min(predictor, 32767), -32768);

            index = index + indexTable(bitand(code, 7) + 1);
            index = max(min(index, 88), 0);

            pcm(dstPos) = int16(predictor);
            dstPos = dstPos + 1;
        end
    end
end

pcm = pcm(1:dstPos - 1);
if ~isempty(totalSamples)
    pcm = pcm(1:min(numel(pcm), totalSamples));
end
end

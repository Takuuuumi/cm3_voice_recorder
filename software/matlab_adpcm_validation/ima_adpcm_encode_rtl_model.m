function [adpcmBytes, meta] = ima_adpcm_encode_rtl_model(pcm, blockAlign)
if nargin < 2
    blockAlign = 256;
end

pcm = int16(pcm(:));
samplesPerBlock = ((blockAlign - 4) * 2) + 1;
numBlocks = ceil(double(numel(pcm)) / double(samplesPerBlock));
adpcmBytes = zeros(numBlocks * blockAlign, 1, 'uint8');

stepTable = int32([ ...
    7 8 9 10 11 12 13 14 16 17 19 21 23 25 28 31 ...
    34 37 41 45 50 55 60 66 73 80 88 97 107 118 130 143 ...
    157 173 190 209 230 253 279 307 337 371 408 449 494 544 598 658 ...
    724 796 876 963 1060 1166 1282 1411 1552 1707 1878 2066 2272 2499 2749 3024 ...
    3327 3660 4026 4428 4871 5358 5894 6484 7132 7845 8630 9493 10442 11487 12635 13899 ...
    15289 16818 18500 20350 22385 24623 27086 29794 32767]);
indexTable = int32([-1 -1 -1 -1 2 4 6 8]);

srcPos = 1;
dstPos = 1;
index = int32(0);

for blockIdx = 1:numBlocks
    remaining = numel(pcm) - srcPos + 1;
    blockSamples = min(samplesPerBlock, remaining);
    blockMem = zeros(blockAlign, 1, 'uint8');

    predictor = int32(pcm(srcPos));
    blockPos = int32(5); % MATLAB 1-based -> RTL byte index 4
    havePendingNibble = false;
    pendingNibble = uint8(0);

    blockMem(1) = uint8(bitand(predictor, 255));
    blockMem(2) = uint8(bitand(bitshift(predictor, -8), 255));
    blockMem(3) = uint8(index);
    blockMem(4) = uint8(0);
    srcPos = srcPos + 1;

    for sampleIdx = 2:blockSamples
        sample = int32(pcm(srcPos));
        step = stepTable(index + 1);
        diff = sample - predictor;
        nibble = uint8(0);

        if diff < 0
            nibble = bitor(nibble, uint8(8));
            diff = -diff;
        end

        vpdiff = bitshift(step, -3);
        if diff >= step
            nibble = bitor(nibble, uint8(4));
            diff = diff - step;
            vpdiff = vpdiff + step;
        end
        if diff >= bitshift(step, -1)
            nibble = bitor(nibble, uint8(2));
            diff = diff - bitshift(step, -1);
            vpdiff = vpdiff + bitshift(step, -1);
        end
        if diff >= bitshift(step, -2)
            nibble = bitor(nibble, uint8(1));
            vpdiff = vpdiff + bitshift(step, -2);
        end

        if bitand(nibble, 8) ~= 0
            predictor = predictor - vpdiff;
        else
            predictor = predictor + vpdiff;
        end
        predictor = max(min(predictor, 32767), -32768);

        index = index + indexTable(bitand(nibble, 7) + 1);
        index = max(min(index, 88), 0);

        if ~havePendingNibble
            pendingNibble = nibble;
            havePendingNibble = true;
        else
            if blockPos <= blockAlign
                blockMem(blockPos) = bitor(pendingNibble, bitshift(bitand(nibble, 15), 4));
                blockPos = blockPos + 1;
            end
            havePendingNibble = false;
            pendingNibble = uint8(0);
        end

        srcPos = srcPos + 1;
    end

    adpcmBytes(dstPos:dstPos + blockAlign - 1) = blockMem;
    dstPos = dstPos + blockAlign;
end

meta.blockAlign = blockAlign;
meta.samplesPerBlock = samplesPerBlock;
meta.numBlocks = numBlocks;
meta.totalSamples = numel(pcm);
end

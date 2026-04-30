function [adpcmBytes, meta] = ima_adpcm_encode_blocked(pcm, blockAlign)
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

index = int32(0);
srcPos = 1;
dstPos = 1;

for blockIdx = 1:numBlocks
    remaining = numel(pcm) - srcPos + 1;
    blockSamples = min(samplesPerBlock, remaining);

    predictor = int32(pcm(srcPos));
    adpcmBytes(dstPos + 0) = uint8(bitand(predictor, 255));
    adpcmBytes(dstPos + 1) = uint8(bitand(bitshift(predictor, -8), 255));
    adpcmBytes(dstPos + 2) = uint8(index);
    adpcmBytes(dstPos + 3) = uint8(0);

    srcPos = srcPos + 1;
    outBytePos = dstPos + 4;
    nibbleShift = 0;
    packedByte = uint8(0);

    for sampleIdx = 2:blockSamples
        sample = int32(pcm(srcPos));
        step = stepTable(index + 1);
        diff = sample - predictor;
        code = int32(0);

        if diff < 0
            code = bitor(code, int32(8));
            diff = -diff;
        end

        delta = bitshift(step, -3);
        tempStep = step;
        if diff >= tempStep
            code = bitor(code, int32(4));
            diff = diff - tempStep;
            delta = delta + tempStep;
        end
        tempStep = bitshift(tempStep, -1);
        if diff >= tempStep
            code = bitor(code, int32(2));
            diff = diff - tempStep;
            delta = delta + tempStep;
        end
        tempStep = bitshift(tempStep, -1);
        if diff >= tempStep
            code = bitor(code, int32(1));
            delta = delta + tempStep;
        end

        if bitand(code, 8) ~= 0
            predictor = predictor - delta;
        else
            predictor = predictor + delta;
        end
        predictor = max(min(predictor, 32767), -32768);

        index = index + indexTable(bitand(code, 7) + 1);
        index = max(min(index, 88), 0);

        if nibbleShift == 0
            packedByte = uint8(bitand(code, 15));
            nibbleShift = 4;
        else
            packedByte = bitor(packedByte, uint8(bitshift(bitand(code, 15), 4)));
            adpcmBytes(outBytePos) = packedByte;
            outBytePos = outBytePos + 1;
            nibbleShift = 0;
            packedByte = uint8(0);
        end

        srcPos = srcPos + 1;
    end

    if nibbleShift ~= 0
        adpcmBytes(outBytePos) = packedByte;
    end

    dstPos = dstPos + blockAlign;
end

meta.blockAlign = blockAlign;
meta.samplesPerBlock = samplesPerBlock;
meta.numBlocks = numBlocks;
meta.totalSamples = numel(pcm);
end

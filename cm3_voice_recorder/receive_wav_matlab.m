function receive_wav_matlab()
% Receive the WAV byte stream from the FPGA UART and save it directly.
%
% Usage:
%   1. Close SSCOM or any other serial tool using COM5.
%   2. Run receive_wav_matlab in MATLAB.
%   3. Reset/run the Cortex-M program so it sends the WAV stream.
%
% The script synchronizes on the RIFF header, reads the WAV file size from
% the header, then saves the exact binary bytes to D:\downloads.

port = "COM5";
baud = 230400;
outputDir = "D:\downloads";
maxWavBytes = 8 * 1024 * 1024;
chunkBytes = 4096;
pollSeconds = 0.05;
receiveIdleTimeoutSeconds = 10;

% Release a serial object left behind by the old script version.
try
    evalin("base", "if exist('s','var'), clear s; end");
catch
end
pause(0.2);

if ~isfolder(outputDir)
    mkdir(outputDir);
end

outFile = fullfile(outputDir, ...
    "record_" + string(datetime("now", "Format", "yyyy_MM_dd_HH-mm-ss")) + ".wav");

disp("Opening " + port + " at " + baud + " baud...");
availablePorts = serialportlist("available");
allPorts = serialportlist("all");

if ~any(availablePorts == port)
    disp("Available serial ports:");
    disp(availablePorts);
    disp("All detected serial ports:");
    disp(allPorts);
    error("Port %s is not available. Close SSCOM/other serial tools, or change the port variable in this script.", port);
end

try
    s = serialport(port, baud, "Timeout", 1);
    flush(s);

    disp("Waiting for serial data and RIFF header. Start/reset the board now.");

    riff = uint8('RIFF');
    stash = uint8([]);
    waitTimer = tic;

    while true
        available = s.NumBytesAvailable;
        if available > 0
            bytes = uint8(read(s, available, "uint8"));
            stash = [stash, bytes(:).']; %#ok<AGROW>

            idx = strfind(stash, riff);
            if ~isempty(idx)
                stash = stash(idx(1) + numel(riff):end);
                break;
            end

            if numel(stash) > 3
                stash = stash(end-2:end);
            end
        else
            pause(pollSeconds);
            if toc(waitTimer) >= 30
                disp("Still waiting for serial data...");
                waitTimer = tic;
            end
        end
    end

    [sizeBytes, stash] = takeBytes(s, stash, 4, receiveIdleTimeoutSeconds, pollSeconds);
    riffSize = uint32(sizeBytes(1)) + ...
               bitshift(uint32(sizeBytes(2)), 8) + ...
               bitshift(uint32(sizeBytes(3)), 16) + ...
               bitshift(uint32(sizeBytes(4)), 24);
    totalBytes = double(riffSize) + 8;

    if totalBytes < 12 || totalBytes > maxWavBytes
        error("Invalid WAV size from RIFF header: %u bytes", totalBytes);
    end

    disp("RIFF found. Expecting " + totalBytes + " bytes...");

    fid = fopen(outFile, "wb");
    if fid < 0
        error("Cannot open output file: %s", outFile);
    end
    fwrite(fid, [riff, sizeBytes], "uint8");

    remaining = totalBytes - 8;
    received = 8;
    lastPercent = -1;
    while remaining > 0
        n = min(chunkBytes, remaining);
        [payload, stash] = takeBytes(s, stash, n, receiveIdleTimeoutSeconds, pollSeconds);
        fwrite(fid, payload, "uint8");
        remaining = remaining - numel(payload);
        received = received + numel(payload);

        percent = floor(100 * received / totalBytes);
        if percent >= lastPercent + 5
            disp("Received " + received + " / " + totalBytes + " bytes (" + percent + "%)");
            lastPercent = percent;
        end
    end

    fclose(fid);
    fid = -1;

    clear s;

    disp("Saved WAV:");
    disp(outFile);
    disp("Bytes: " + totalBytes);
catch ME
    if exist("fid", "var") && fid >= 0
        fclose(fid);
    end
    if exist("s", "var")
        clear s;
    end
    rethrow(ME);
end

end

function [data, stash] = takeBytes(s, stash, count, idleTimeoutSeconds, pollSeconds)
data = uint8([]);
idleTimer = tic;

while numel(data) < count
    if ~isempty(stash)
        n = min(count - numel(data), numel(stash));
        data = [data, stash(1:n)]; %#ok<AGROW>
        stash = stash(n + 1:end);
        idleTimer = tic;
        continue;
    end

    available = s.NumBytesAvailable;
    if available > 0
        bytes = uint8(read(s, available, "uint8"));
        stash = bytes(:).';
        idleTimer = tic;
    else
        if toc(idleTimer) > idleTimeoutSeconds
            error("Serial stopped before the WAV file was complete. Missing %u bytes.", count - numel(data));
        end
        pause(pollSeconds);
    end
end
end

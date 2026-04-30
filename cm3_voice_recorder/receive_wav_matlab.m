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
baud = 38400;
timeoutSeconds = 30;
outputDir = "D:\downloads";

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
    s = serialport(port, baud, "Timeout", timeoutSeconds);
    flush(s);

    disp("Waiting for RIFF header. Start/reset the board now.");

    riff = uint8('RIFF');
    window = uint8([]);

    while true
        b = uint8(read(s, 1, "uint8"));
        b = b(:).';
        window = [window, b]; %#ok<AGROW>
        if numel(window) > 4
            window = window(end-3:end);
        end
        if numel(window) == 4 && all(window == riff)
            break;
        end
    end

    sizeBytes = uint8(read(s, 4, "uint8"));
    sizeBytes = sizeBytes(:).';
    riffSize = uint32(sizeBytes(1)) + ...
               bitshift(uint32(sizeBytes(2)), 8) + ...
               bitshift(uint32(sizeBytes(3)), 16) + ...
               bitshift(uint32(sizeBytes(4)), 24);
    totalBytes = double(riffSize) + 8;

    if totalBytes < 12 || totalBytes > 1024 * 1024
        error("Invalid WAV size from RIFF header: %u bytes", totalBytes);
    end

    disp("RIFF found. Expecting " + totalBytes + " bytes...");

    remaining = totalBytes - 8;
    payload = uint8(read(s, remaining, "uint8"));
    payload = payload(:).';
    data = [riff, sizeBytes, payload];

    fid = fopen(outFile, "wb");
    if fid < 0
        error("Cannot open output file: %s", outFile);
    end
    fwrite(fid, data, "uint8");
    fclose(fid);
    fid = -1;

    clear s;

    disp("Saved WAV:");
    disp(outFile);
    disp("Bytes: " + numel(data));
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

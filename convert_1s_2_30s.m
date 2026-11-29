% convet 1s sample to 30s
%% RINEX 3.x 观测文件 1s -> 30s 抽稀脚本
clear; clc;

inputFile  = 'D:\raPPPid-5.2\DATA\OBS\SEPT0910_merged.22O';
outputFile = 'D:\raPPPid-5.2\DATA\OBS\SEPT0910_merged_30s.22O';

% 读取全部行（保留换行符）
rawText = fileread(inputFile);
lines   = regexp(rawText, '\r\n|\n|\r', 'split');
% 若末尾有空行，去掉最后一个多余空元素
if isempty(lines{end})
    lines(end) = [];
end

outLines = {};
inHeader = true;
keepEpoch = false;

for i = 1:numel(lines)
    line = lines{i};

    % 1. 处理文件头
    if inHeader
        % 修改 INTERVAL 行
        if contains(line, 'INTERVAL')
            line = sprintf('%10.3f%50sINTERVAL', 30.000, '');
        end
        outLines{end+1, 1} = line; %#ok<AGROW>

        if contains(line, 'END OF HEADER')
            inHeader = false;
        end
        continue;
    end

    % 2. 处理观测数据区：遇到历元标记行 '>'
    if startsWith(strtrim(line), '>')
        % 解析历元时间：> YYYY MM DD HH MM SS.SSSSSSS
        tokens = sscanf(line(2:end), '%d %d %d %d %d %f');
        if numel(tokens) >= 6
            sec = tokens(6);
            % 判断是否为 0 秒或 30 秒（允许微小浮点误差）
            rem30 = mod(sec, 30);
            keepEpoch = (rem30 < 1e-4) || (abs(rem30 - 30) < 1e-4);
        else
            keepEpoch = false;
        end

        if keepEpoch
            outLines{end+1, 1} = line; %#ok<AGROW>
        end
    else
        % 3. 卫星观测行：跟随当前历元的保留状态
        if keepEpoch
            outLines{end+1, 1} = line; %#ok<AGROW>
        end
    end
end

% 写出新文件（使用 LF 或 CRLF 均可，这里统一用 \n）
fid = fopen(outputFile, 'w');
assert(fid ~= -1, '无法创建输出文件: %s', outputFile);
fprintf(fid, '%s\n', outLines{:});
fclose(fid);

fprintf('抽稀完成！已保存至: %s\n', outputFile);
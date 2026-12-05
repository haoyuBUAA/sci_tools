%% RINEX 3.x 观测文件 1s -> 30s 文件夹批处理脚本
clear; clc;

inputDir  = 'D:\raPPPid-5.2\DATA\OBS';   % 待处理的输入文件夹
outputDir = inputDir;                     % 输出文件夹（默认同目录；如需单独存放可修改路径）
suffix    = '_30s';                       % 输出文件名后缀

% 若指定了独立输出目录且不存在，则自动创建
if ~exist(outputDir, 'dir')
    mkdir(outputDir);
end

% 获取文件夹内所有条目（排除 . 和 ..）
items = dir(inputDir);
items = items(~[items.isdir]);

% 匹配 RINEX 观测文件（兼容常见扩展名如 .22O、.23O、.rnx、.obs 等，不区分大小写）
obsFiles = {};
for k = 1:numel(items)
    fname = items(k).name;
    [~, ~, ext] = fileparts(fname);

    % 跳过已经是抽稀结果的文件，避免重复处理
    if endsWith(fname, [suffix, ext], 'IgnoreCase', true)
        continue;
    end

    % 常见 RINEX 观测文件后缀：.xxO（如 .22O）或 .rnx / .obs
    if regexpi(ext, '^\.\d{2}o$') || strcmpi(ext, '.rnx') || strcmpi(ext, '.obs')
        obsFiles{end+1, 1} = fullfile(inputDir, fname); %#ok<AGROW>
    end
end

if isempty(obsFiles)
    fprintf('在文件夹 "%s" 中未找到可处理的观测文件。\n', inputDir);
    return;
end

fprintf('共找到 %d 个观测文件，开始批处理...\n\n', numel(obsFiles));

successCount = 0;
for k = 1:numel(obsFiles)
    inFile = obsFiles{k};
    [inPath, baseName, ext] = fileparts(inFile);
    outFile = fullfile(outputDir, [baseName, suffix, ext]);

    try
        processSingleObsFile(inFile, outFile);
        fprintf('[%d/%d] 成功: %s -> %s%s\n', ...
            k, numel(obsFiles), [baseName, ext], [baseName, suffix], ext);
        successCount = successCount + 1;
    catch ME
        warning('处理文件失败: %s\n原因: %s', inFile, ME.message);
    end
end

fprintf('\n批处理完成！成功转换 %d / %d 个文件。\n', successCount, numel(obsFiles));


%% 单文件抽稀核心函数
function processSingleObsFile(inputFile, outputFile)
    % 读取全部行
    rawText = fileread(inputFile);
    lines   = regexp(rawText, '\r\n|\n|\r', 'split');
    if ~isempty(lines) && isempty(lines{end})
        lines(end) = [];
    end

    outLines  = {};
    inHeader  = true;
    keepEpoch = false;

    for i = 1:numel(lines)
        line = lines{i};

        % 1. 处理文件头
        if inHeader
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
            tokens = sscanf(line(2:end), '%d %d %d %d %d %f');
            if numel(tokens) >= 6
                sec   = tokens(6);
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

    fid = fopen(outputFile, 'w');
    assert(fid ~= -1, '无法创建输出文件: %s', outputFile);
    cleanupObj = onCleanup(@() fclose(fid)); %#ok<NASGU>
    fprintf(fid, '%s\n', outLines{:});
end
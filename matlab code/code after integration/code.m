clear all; clc; close all;

roots = {fileparts(mfilename('fullpath')), fullfile(fileparts(mfilename('fullpath')), '..', '..'), ...
         fullfile(fileparts(mfilename('fullpath')), 'Assignment1'), pwd, fullfile(pwd, '..', '..'), fullfile(pwd, 'Assignment1')};
ok = find(cellfun(@(r) isfile(fullfile(r, 'participants.csv')), roots), 1);
if isempty(ok), error('participants.csv not found. Set rootDir manually.'); end
rootDir = roots{ok};

BELL_TEST_folder = fullfile(rootDir, 'BELL_TEST');

fileList = dir(BELL_TEST_folder);

%part2
% RQ1 – Cognitive Acquisition 
% How does concurrent postural demand affect the acquisition of a novel cognitive task? 
% Investigate changes in cognitive performance across the learning trials of Groups A and B. 
% • Plot cognitive performance as a function of trial number. 
% • Compare the evolution of performance between the two learning conditions. 
% • Compare cognitive performance in the stable-standing pre-test and post-test for Groups A 
% and B, before and after their respective training phases

% RQ2 – Prior Learning and Learning Context 
% How do prior cognitive learning and the context in which the task is learned affect subsequent 
% dual-task performance? 
% Compare the performance of Groups A, B, and C during the first common dual-task trial on the 
% wobble board. 
% • Visualize and compare the cognitive performance across the three groups and interpret 
% potential differences in relation to prior training and learning context. 

%1. loop the subjects 1: 29

opts = detectImportOptions(fullfile(rootDir, 'participants.csv'));
  opts.DataLines = [2, inf];
  participantsData = readtable(fullfile(rootDir, 'participants.csv'), opts);
subjectFolders = dir(fullfile(BELL_TEST_folder, 'S*'));
subjectFolders = subjectFolders([subjectFolders.isdir]);

allSubjectData = cell(length(subjectFolders), 1);

for i = 1:length(subjectFolders)
    filePath = fullfile(subjectFolders(i).folder, subjectFolders(i).name, 'bell_Scores.CSV');
    
    if isfile(filePath)
        allSubjectData{i} = readtable(filePath);
    end
end
%2. subjects as a tables , access each  bell test score
participantsData.Index = (1:height(participantsData))';

group_A = participantsData(strcmp(participantsData.Group, 'A'), {'Index', 'Participant_ID'});
group_B = participantsData(strcmp(participantsData.Group, 'B'), {'Index', 'Participant_ID'});
group_C = participantsData(strcmp(participantsData.Group, 'C'), {'Index', 'Participant_ID'});

%3. find mean, std deviation of bell performance for each group A,B
numTrials_A = height(allSubjectData{group_A.Index(1)});
perf_A = zeros(height(group_A), numTrials_A);
for i = 1:height(group_A)
    data = allSubjectData{group_A.Index(i)}.N_Bells_40s';
    data(isnan(data)) = 0;
    perf_A(i, :) = data;
end

numTrials_B = height(allSubjectData{group_B.Index(1)});
perf_B = zeros(height(group_B), numTrials_B);
for i = 1:height(group_B)
    data = allSubjectData{group_B.Index(i)}.N_Bells_40s';
    data(isnan(data)) = 0;
    perf_B(i, :) = data;
end

numTrials_C = height(allSubjectData{group_C.Index(1)});
perf_C = zeros(height(group_C), numTrials_C);
for i = 1:height(group_C)
    data = allSubjectData{group_C.Index(i)}.N_Bells_40s';
    data(isnan(data)) = 0;
    perf_C(i, :) = data;
end

mean_A = mean(perf_A, 1);
std_A  = std(perf_A, 0, 1);

mean_B = mean(perf_B, 1);
std_B  = std(perf_B, 0, 1);

mean_C = mean(perf_C, 1);
std_C  = std(perf_C, 0, 1);


%plot trials comparison

figure; hold on; grid on;

errorbar(1:numTrials_A, mean_A, std_A, '-o', 'LineWidth', 1.5, 'DisplayName', 'Group A');
errorbar(1:numTrials_B, mean_B, std_B, '-s', 'LineWidth', 1.5, 'DisplayName', 'Group B');

trials_C = 13:(12+numTrials_C);
errorbar(trials_C, mean_C, std_C, '-d', 'LineWidth', 1.5, 'DisplayName', 'Group C');

plot([1, 1], [mean_A(1), mean_B(1)], 'p', 'MarkerSize', 12, 'LineStyle', 'none', ...
    'MarkerFaceColor', 'y', 'MarkerEdgeColor', 'k', 'DisplayName', 'Pre-learning (Trial 1)');

plot([12, 12], [mean_A(12), mean_B(12)], 'p', 'MarkerSize', 12, 'LineStyle', 'none', ...
    'MarkerFaceColor', 'g', 'MarkerEdgeColor', 'k', 'DisplayName', 'Post-learning (Trial 12)');

plot([13, 13, 13], [mean_A(13), mean_B(13), mean_C(1)], 'p', 'MarkerSize', 13, 'LineStyle', 'none', ...
    'MarkerFaceColor', 'c', 'MarkerEdgeColor', 'k', 'DisplayName', 'first common task ''WB''');

plot([18, 18, 18], [mean_A(18), mean_B(18), mean_C(end)], 'p', 'MarkerSize', 12, 'LineStyle', 'none', ...
    'MarkerFaceColor', 'm', 'MarkerEdgeColor', 'k', 'DisplayName', 'last common task ''WB''');

xline(1, '--k', 'HandleVisibility', 'off');
xline(12, '--k', 'HandleVisibility', 'off');
xline(13, '--k', 'HandleVisibility', 'off');
xline(18, '--k', 'HandleVisibility', 'off');

xticks(1:max([numTrials_A, numTrials_B, 12+numTrials_C]));
xlabel('Trial Number');
ylabel('Number of Bells (40s)');
title('Cognitive Performance Across Trials (Mean \pm STD)');
legend('Location', 'best');
hold off;


learning_rate_A = (mean_A(12) - mean_A(1)) / mean_A(1) * 100;
learning_rate_B = (mean_B(12) - mean_B(1)) / mean_B(1) * 100;
learning_rate_c =((mean_C(end)-mean_C(1))/mean_C(1))*100;
fprintf('Learning Rate A (Trial 1->12): %.2f%%\n', learning_rate_A);
fprintf('Learning Rate B (Trial 1->12): %.2f%%\n', learning_rate_B);
fprintf('Improvement Rate C (Trial 1->6): %.2f%%\n', learning_rate_c);


fprintf('\nRQ1: Standing Pre-test vs Post-test\n');
fprintf('Trial 1  (Pre):  A=%.2f  B=%.2f\n', mean_A(1), mean_B(1));
fprintf('Trial 12 (Post): A=%.2f  B=%.2f\n', mean_A(12), mean_B(12));

fprintf('\nRQ2: Common wobble board "WB" Trials\n');
fprintf('Trial 13 (First WB): A=%.2f  B=%.2f  C=%.2f\n', mean_A(13), mean_B(13), mean_C(1));
fprintf('Trial 18 (Last WB):  A=%.2f  B=%.2f  C=%.2f\n', mean_A(18), mean_B(18), mean_C(end));

% clear; clc; close all;

fprintf('Using data folder: %s\n', rootDir);

outDir = fullfile(rootDir, 'results_RQ3');
if ~exist(outDir, 'dir'), mkdir(outDir); end

N_TARGETS  = 35;                                  % target bells per trial
CONDITIONS = ["ST" "AP" "ML" "FO"];
groups     = ["A" "B" "C"];
grpColors  = [0 0.447 0.741; 0.850 0.325 0.098; 0.929 0.694 0.125];  % A blue, B orange, C yellow
grpMarkers = {'o', 's', 'd'};
grpOffsets = [-0.12 0 0.12];                      % small x-shift so error bars do not overlap

%% DATA  
% participants.csv is read explicitly (header in line 1, data from line 2, every column as text).
% Without this, MATLAB's auto-detection can take the first rows as header lines when the
% Laterality Quotient has decimal commas, silently dropping S01-S03.
optsP = detectImportOptions(fullfile(rootDir, 'participants.csv'), 'Delimiter', ';', ...
        'Encoding', 'UTF-8', 'VariableNamingRule', 'preserve');
optsP.VariableNamesLine = 1;
optsP.DataLines = [2 Inf];
optsP = setvartype(optsP, optsP.VariableNames, 'string');   % Laterality Quotient is not used in RQ3/RQ4
P   = readtable(fullfile(rootDir, 'participants.csv'), optsP);
nP  = height(P);
assert(nP == 29, 'participants.csv: expected 29 participants, read %d', nP);
GRP = upper(strtrim(P.Group));
DATA = nan(nP, 4, 3);

for i = 1:nP
    S = readScores(fullfile(rootDir, 'BELL_TEST', P.Participant_ID(i), 'bell_Scores.csv'));
    if GRP(i) == "C", firstTrial = 2; else, firstTrial = 14; end
    for k = 1:4
        c = find(CONDITIONS == upper(strtrim(P.(sprintf('Dual_%d', k))(i))));
        assert(~isempty(c), 'Unknown condition for %s', P.Participant_ID(i));
        r = find(S.Trial == firstTrial + k - 1, 1);
        if isempty(r) || isnan(S.N_Bells_40s(r))
            warning('%s: trial %d (%s) has no valid score, excluded from paired analysis', ...
                P.Participant_ID(i), firstTrial + k - 1, CONDITIONS(c));
            continue
        end
        DATA(i, c, :) = [100 * S.N_Bells_40s(r) / N_TARGETS, S.N_Bells_40s(r), S.N_Errors_40s(r)];
    end
end

complete = all(~isnan(DATA(:, :, 1)), 2);         % participants with all 4 conditions
Gc = GRP(complete);                               % group of each complete-case participant
fprintf('Participants in list: %d | with all 4 conditions: %d\n', nP, sum(complete));

grpLabels = arrayfun(@(g) sprintf('Group %s (n = %d)', g, sum(Gc == g)), groups, 'UniformOutput', false);

%% FIGURES + DESCRIPTIVES (one per variable)
varNames  = {'Bells_pct', 'Bells', 'Errors'};
varLabels = {'Correct bells (%)', 'Correct bells (n)', 'Errors (n)'};
varTitles = {'Correct bells (%) by postural condition', ...
             'Number of correct bells by postural condition', ...
             'Number of errors by postural condition'};

for v = 1:3
    X = DATA(complete, :, v);                     % same participants for all variables

    % Descriptive statistics by group (mean and SD per condition)
    desc = table();
    for g = 1:numel(groups)
        Xg = X(Gc == groups(g), :);
        desc = [desc; table(repmat(groups(g), 4, 1), CONDITIONS', mean(Xg, 1)', std(Xg, 0, 1)', ...
            repmat(size(Xg, 1), 4, 1), 'VariableNames', {'Group', 'Condition', 'Mean', 'SD', 'n'})]; %#ok<AGROW>
    end
    fprintf('\n===== %s =====\n', varNames{v});
    disp(desc);
    writetable(desc, fullfile(outDir, sprintf('RQ3_%s_descriptives.csv', varNames{v})));

    % Figure: mean +/- SD per group across postural conditions
    fig = figure('Color', 'w', 'Position', [100 100 700 450]); hold on;
    h = gobjects(numel(groups), 1);
    for g = 1:numel(groups)
        Xg = X(Gc == groups(g), :);
        h(g) = errorbar((1:4) + grpOffsets(g), mean(Xg, 1), std(Xg, 0, 1), ['-' grpMarkers{g}], ...
            'Color', grpColors(g, :), 'LineWidth', 1.8, 'CapSize', 6, ...
            'MarkerSize', 7, 'MarkerFaceColor', grpColors(g, :));
    end
    xticks(1:4); xticklabels(CONDITIONS); xlim([0.5 4.5]);
    xlabel('Postural condition'); ylabel(varLabels{v});
    legend(h, grpLabels, 'Location', 'best'); legend boxoff;
    title({varTitles{v}});
    grid on; box off;
    print(fig, fullfile(outDir, sprintf('RQ3_%s_groups.png', varNames{v})), '-dpng', '-r300');
end

%% STATISTICAL ANALYSIS (RQ3): Group (A, B, C) x Postural condition (ST, AP, ML, FO)
% Two-way MIXED ANOVA on the % of correct bells:
%   - Group     = between-subjects factor (A, B, C)
%   - Condition = within-subjects factor (ST, AP, ML, FO)
% It tests (1) whether groups differ overall, (2) whether posture (condition) affects
% performance, and (3) whether the effect of posture differs between groups (interaction).
Y  = DATA(complete, :, 1);                               % participants x 4 conditions (% correct)
MA = mixedAnova(Y, Gc);

fprintf('\n===== RQ3: mixed ANOVA, %% correct bells (n = %d) =====\n', size(Y, 1));
disp(MA.table);
fprintf('Greenhouse-Geisser epsilon (used for Condition and Group x Condition): %.3f\n', MA.eps);
writetable(MA.table, fullfile(outDir, 'RQ3_mixed_anova.csv'));

% Post-hoc for the Group effect: Welch t-tests on each participant's mean over the 4 conditions + Holm
y  = mean(Y, 2);
yg = arrayfun(@(g) y(Gc == g), groups, 'UniformOutput', false);   % 1x3 cell, one vector per group
fprintf('\nMean %% correct bells over the 4 conditions, by group:\n');
for g = 1:numel(groups)
    fprintf('Group %s (n = %d): %.2f +/- %.2f\n', groups(g), numel(yg{g}), mean(yg{g}), std(yg{g}));
end
gp    = nchoosek(1:numel(groups), 2);
gName = groups(gp(:, 1))' + " vs " + groups(gp(:, 2))';
[pW, tW] = arrayfun(@(j) welchT(yg{gp(j, 1)}, yg{gp(j, 2)}), (1:size(gp, 1))');
postG = table(gName, tW, pW, holmCorrection(pW), 'VariableNames', {'Pair', 't', 'p_raw', 'p_holm'});
disp(postG);
writetable(postG, fullfile(outDir, 'RQ3_group_posthoc.csv'));

%% CONTROL: mean % correct per group and condition
G = cell2mat(arrayfun(@(g) mean(DATA(GRP == g, :, 1), 1, 'omitnan'), groups', 'UniformOutput', false));
fprintf('\nMean Bells_pct by group and condition:\n');
disp(array2table(G, 'RowNames', cellstr(groups), 'VariableNames', cellstr(CONDITIONS)));

% clear; clc; close all;

% roots = {fileparts(mfilename('fullpath')), fullfile(fileparts(mfilename('fullpath')), 'Assignment1'), ...
%          pwd, fullfile(pwd, 'Assignment1')};
% ok = find(cellfun(@(r) isfile(fullfile(r, 'participants.csv')), roots), 1);
% if isempty(ok), error('participants.csv not found. Set rootDir manually.'); end
% rootDir = roots{ok};
% fprintf('Using data folder: %s\n', rootDir);

outDir = fullfile(rootDir, 'results_RQ4');
if ~exist(outDir, 'dir'), mkdir(outDir); end

T_WINDOW_MS = 40000;                              % analysis window (first 40 s)
CHI         = 5.991;                              % chi-square, 95% confidence, 2 DOF
% CONDITIONS  = ["ST" "AP" "ML" "FO"];
% groups      = ["A" "B" "C"];
% grpColors   = [0 0.447 0.741; 0.850 0.325 0.098; 0.929 0.694 0.125];
% grpMarkers  = {'o', 's', 'd'};
% grpOffsets  = [-0.12 0 0.12];

varNames  = {'RMS_AP', 'RMS_ML', 'Area95', 'JERK'};
varLabels = {'RMS AP (m/s^2)', 'RMS ML (m/s^2)', '95% ellipse area (m^2/s^4)', 'JERK (m^2/s^5)'};
varTitles = {'Trunk RMS acceleration (AP) by postural condition', ...
             'Trunk RMS acceleration (ML) by postural condition', ...
             '95% AP-ML ellipse area by postural condition', ...
             'Trunk JERK by postural condition'};
LOG_VARS  = [false false true true];              % log10 transform before the tests

%% DATA
% P   = readtable(fullfile(rootDir, 'participants.csv'), 'Delimiter', ';', 'DecimalSeparator', ',', ...
%         'TextType', 'string', 'Encoding', 'UTF-8', 'VariableNamingRule', 'preserve');
% nP  = height(P);
% GRP = upper(strtrim(P.Group));
DATA = nan(nP, 4, 4);                             % participants x conditions x metrics

for i = 1:nP
    pid    = char(P.Participant_ID(i));
    folder = fullfile(rootDir, 'BELL_TEST', pid);
    if GRP(i) == "C", firstTrial = 2; else, firstTrial = 14; end
    for k = 1:4
        c = find(CONDITIONS == upper(strtrim(P.(sprintf('Dual_%d', k))(i))));
        assert(~isempty(c), 'Unknown condition for %s', pid);
        trialNum = firstTrial + k - 1;
        f = findIMU(folder, pid, trialNum);
        if isempty(f)
            warning('%s: IMU file for trial %d (%s) not found, excluded.', pid, trialNum, CONDITIONS(c));
            continue
        end
        [m, valid, dur] = imuMetrics(f, T_WINDOW_MS, CHI);
        if ~valid
            warning('%s: trial %d (%s) IMU unusable, excluded.', pid, trialNum, CONDITIONS(c));
            continue
        end
        if dur < T_WINDOW_MS / 1000 - 1
            warning('%s: trial %d IMU lasts only %.1f s (< 40 s).', pid, trialNum, dur);
        end
        DATA(i, c, :) = m;
    end
end

% Pairs of conditions for the post-hoc tests (these two lines used to live in the RQ3 block)
pairs    = nchoosek(1:4, 2);
pairName = CONDITIONS(pairs(:, 1))' + " vs " + CONDITIONS(pairs(:, 2))';
omnibus  = table();                               % summary of omnibus tests


XALL = cell(1, 4);

%% ANALYSIS + FIGURES (one per metric)
for v = 1:4
    complete = all(~isnan(DATA(:, :, v)), 2);     % participants with all 4 conditions for this metric
    X  = DATA(complete, :, v);
    Gc = GRP(complete);
    n  = size(X, 1);
    if n < 3, warning('%s: not enough complete cases (n = %d).', varNames{v}, n); continue; end
    grpLabels = arrayfun(@(g) sprintf('Group %s (n = %d)', g, sum(Gc == g)), groups, 'UniformOutput', false);

    if LOG_VARS(v), Xt = log10(max(X, realmin)); scaleTxt = '(log10 values)'; else, Xt = X; scaleTxt = ''; end

    % Descriptive statistics on raw values (all groups pooled)
    desc = table(CONDITIONS', mean(X)', std(X)', median(X)', ...
        'VariableNames', {'Condition', 'Mean', 'SD', 'Median'});
    fprintf('\n===== %s (n = %d) =====\n', varNames{v}, n);
    disp(desc);

    % Repeated-measures ANOVA
    A = rmAnova(Xt);
    fprintf('RM-ANOVA %s: F(%d,%d) = %.3f, p = %.4f | Greenhouse-Geisser: eps = %.3f, p = %.4f | partial eta2 = %.3f\n', ...
        scaleTxt, A.df1, A.df2, A.F, A.p, A.eps, A.pGG, A.eta2p);
    omnibus = [omnibus; table(string(varNames{v}), n, A.F, A.df1, A.df2, A.p, A.eps, A.pGG, A.eta2p, ...
        'VariableNames', {'Metric', 'N', 'F', 'df1', 'df2', 'p', 'epsGG', 'p_GG', 'eta2p'})]; %#ok<AGROW>

    % Post-hoc: paired t-tests (6 pairs) + Holm correction
    [pRaw, tStat] = arrayfun(@(j) pairedT(Xt(:, pairs(j, 1)), Xt(:, pairs(j, 2))), (1:size(pairs, 1))');
    post = table(pairName, tStat, pRaw, holmCorrection(pRaw), ...
        'VariableNames', {'Pair', 't', 'p_raw', 'p_holm'});
    disp(post);

    writetable(desc, fullfile(outDir, sprintf('RQ4_%s_descriptives.csv', varNames{v})));
    writetable(post, fullfile(outDir, sprintf('RQ4_%s_posthoc.csv', varNames{v})));
    XALL{v} = X;

    % Figure: mean +/- SEM per group across postural conditions
    fig = figure('Color', 'w', 'Position', [100 100 900 450]); hold on;
    h = gobjects(numel(groups), 1);
    for g = 1:numel(groups)
        Xg = X(Gc == groups(g), :);
        if isempty(Xg), continue; end
        sem = std(Xg, 0, 1) / sqrt(size(Xg, 1));
        h(g) = errorbar((1:4) + grpOffsets(g), mean(Xg, 1), sem, ['-' grpMarkers{g}], ...
            'Color', grpColors(g, :), 'LineWidth', 1.8, 'CapSize', 6, ...
            'MarkerSize', 7, 'MarkerFaceColor', grpColors(g, :));
    end
    xticks(1:4); xticklabels(CONDITIONS); xlim([0.5 4.5]);
    if ismember(varNames{v}, {'Area95', 'JERK'}), ylim([0 max(ylim)]); end
    xlabel('Postural condition'); ylabel(varLabels{v});
    valid = isgraphics(h);
    legend(h(valid), grpLabels(valid), 'Location', 'northeastoutside'); legend boxoff;
    title({varTitles{v}});
    grid on; box off;
    lightStyle(fig);
    print(fig, fullfile(outDir, sprintf('RQ4_%s_groups.png', varNames{v})), '-dpng', '-r300');
end

writetable(omnibus, fullfile(outDir, 'RQ4_omnibus_tests.csv'));
disp(omnibus);

%% FIGURE: pooled groups, individual participants (light blue) + mean +/- SD (black)
fig = figure('Color', 'w', 'Position', [100 100 1100 700]);
for v = 1:4
    if numel(XALL) < v || isempty(XALL{v}), continue; end
    X = XALL{v};
    subplot(2, 2, v); hold on;
    plot(1:4, X', '-', 'Color', [0.45 0.70 0.95]);
    errorbar(1:4, mean(X), std(X), '-ks', 'LineWidth', 2, 'CapSize', 8, 'MarkerFaceColor', 'k');
    xticks(1:4); xticklabels(CONDITIONS); xlim([0.5 4.5]);
    xlabel('Postural condition'); ylabel(varLabels{v});
    title(sprintf('%s (n = %d)', strrep(varNames{v}, '_', ' '), size(X, 1)));
    grid on; box off;
end
lightStyle(fig);
print(fig, fullfile(outDir, 'RQ4_pooled_individuals.png'), '-dpng', '-r300');

%% LOCAL FUNCTIONS
function S = readScores(f)
% bell_Scores.csv: ';' separator, BOM, "Nan" text, empty trailing rows/columns
    opts = detectImportOptions(f, 'Delimiter', ';', 'Encoding', 'UTF-8');
    vars = {'Trial', 'N_Bells_40s', 'N_Errors_40s'};
    opts = setvartype(opts, vars, 'double');
    opts = setvaropts(opts, vars, 'TreatAsMissing', {'Nan', 'NaN', 'nan', ''});
    S = readtable(f, opts);
    S = S(~isnan(S.Trial), vars);
end

function f = findIMU(folder, pid, trialNum)
% Handles 'S01_14_imu_filtered.csv', 'S01 14_imu_filtered.csv' and wildcard fallback
    f = '';
    c1 = fullfile(folder, sprintf('%s_%02d_imu_filtered.csv', pid, trialNum));
    c2 = fullfile(folder, sprintf('%s %02d_imu_filtered.csv', pid, trialNum));
    if isfile(c1), f = c1; return; end
    if isfile(c2), f = c2; return; end
    d = dir(fullfile(folder, sprintf('*%02d*imu*.csv', trialNum)));
    if ~isempty(d), f = fullfile(d(1).folder, d(1).name); end
end

function T = readIMU(f)
% Reads an IMU file whatever the delimiter / decimal separator (';' + ',' or ',' + '.')
    need = {'t_ms', 'acc_ml', 'acc_ap'};
    T = readtable(f, 'VariableNamingRule', 'preserve');
    if ~all(ismember(need, T.Properties.VariableNames))
        T = readtable(f, 'Delimiter', ';', 'DecimalSeparator', ',', 'VariableNamingRule', 'preserve');
    end
    assert(all(ismember(need, T.Properties.VariableNames)), 'Missing IMU columns in %s', f);
    for q = 1:numel(need)                         % text columns (decimal comma) -> double
        col = T.(need{q});
        if ~isnumeric(col)
            T.(need{q}) = str2double(strrep(string(col), ',', '.'));
        end
    end
end

function [m, valid, dur] = imuMetrics(f, tWinMs, chi)
% [RMS_AP RMS_ML Area95 JERK] on the first tWinMs milliseconds of the trial
    T = readIMU(f);
    T = T(T.t_ms <= tWinMs, :);
    m = nan(1, 4); valid = false; dur = 0;
    if height(T) < 10, return; end
    dur = (max(T.t_ms) - min(T.t_ms)) / 1000;
    dt  = median(diff(T.t_ms)) / 1000;
    ml  = T.acc_ml - mean(T.acc_ml, 'omitnan');
    ap  = T.acc_ap - mean(T.acc_ap, 'omitnan');
    good = ~isnan(ml) & ~isnan(ap);
    if sum(good) < 10, return; end

    rmsML = sqrt(mean(ml(good) .^ 2));
    rmsAP = sqrt(mean(ap(good) .^ 2));
    C     = cov([ml(good), ap(good)]);            % 2x2 covariance matrix (ML, AP)
    area  = pi * chi * sqrt(max(det(C), 0));      % 95% ellipse: pi * chi2 * sqrt(lambda1*lambda2)
    dml   = diff(T.acc_ml) / dt;
    dap   = diff(T.acc_ap) / dt;
    jerk  = 0.5 * sum((dap .^ 2 + dml .^ 2) * dt, 'omitnan');

    m = [rmsAP, rmsML, area, jerk];
    valid = true;
end

function A = rmAnova(X)
% One-way repeated-measures ANOVA (X: n subjects x k conditions); p via betainc (no toolbox needed)
    [n, k] = size(X);
    gm   = mean(X(:));
    ssC  = n * sum((mean(X, 1) - gm) .^ 2);
    ssS  = k * sum((mean(X, 2) - gm) .^ 2);
    ssE  = sum((X(:) - gm) .^ 2) - ssC - ssS;
    df1  = k - 1;  df2 = (k - 1) * (n - 1);
    if ssE <= 0, F = 0; else, F = (ssC / df1) / (ssE / df2); end
    fP   = @(F, d1, d2) betainc(d2 / (d2 + d1 * F), d2 / 2, d1 / 2);

    C = cov(X);  mC = mean(C(:));  rm = mean(C, 2);
    den = (k - 1) * (sum(C(:) .^ 2) - 2 * k * sum(rm .^ 2) + k ^ 2 * mC ^ 2);
    if den > 0, epsGG = k ^ 2 * (trace(C) / k - mC) ^ 2 / den; else, epsGG = 1; end
    epsGG = min(max(epsGG, 1 / (k - 1)), 1);

    A = struct('F', F, 'df1', df1, 'df2', df2, 'p', fP(F, df1, df2), ...
               'eps', epsGG, 'pGG', fP(F, df1 * epsGG, df2 * epsGG), 'eta2p', ssC / (ssC + ssE));
end

function [p, t] = pairedT(a, b)
% Two-sided paired t-test; p from the t distribution via betainc
    d = a(:) - b(:);
    n = numel(d);
    sd = std(d);
    if sd == 0
        if mean(d) == 0, t = 0; p = 1; else, t = Inf; p = 0; end
        return
    end
    t  = mean(d) / (sd / sqrt(n));
    df = n - 1;
    p  = betainc(df / (df + t ^ 2), df / 2, 0.5);
end

function A = mixedAnova(Y, g)
% Two-way mixed ANOVA: Group (between subjects) x Condition (within subjects).
% Y: N subjects x k conditions; g: N x 1 string with the group of each subject.
% p-values from the F distribution via betainc (no toolbox needed).
% Greenhouse-Geisser correction (from the pooled within-group covariance) for the
% Condition and Group x Condition effects.
    [N, k] = size(Y);
    lv = unique(g, 'stable');  a = numel(lv);
    nj = arrayfun(@(l) sum(g == l), lv);  nj = nj(:);
    gm = mean(Y(:));

    cellM = zeros(a, k);                                  % group x condition means
    for j = 1:a, cellM(j, :) = mean(Y(g == lv(j), :), 1); end

    ssBS  = k * sum((mean(Y, 2) - gm) .^ 2);              % between subjects
    ssG   = k * sum(nj .* (mean(cellM, 2) - gm) .^ 2);    % Group
    ssSG  = ssBS - ssG;                                   % subjects within groups (error for Group)
    ssC   = N * sum((mean(Y, 1) - gm) .^ 2);              % Condition
    ssCell = sum(nj .* sum((cellM - gm) .^ 2, 2));
    ssGC  = ssCell - ssG - ssC;                           % Group x Condition
    ssE   = sum((Y(:) - gm) .^ 2) - ssBS - ssC - ssGC;    % Condition x subjects within groups

    dfG = a - 1;  dfC = k - 1;  dfGC = (a - 1) * (k - 1);
    dfSG = N - a;  dfE = (N - a) * (k - 1);
    F   = [(ssG / dfG) / (ssSG / dfSG); (ssC / dfC) / (ssE / dfE); (ssGC / dfGC) / (ssE / dfE)];
    df1 = [dfG; dfC; dfGC];
    df2 = [dfSG; dfE; dfE];

    % Greenhouse-Geisser epsilon from the pooled within-group covariance matrix
    Sp = zeros(k);
    for j = 1:a, Sp = Sp + (nj(j) - 1) * cov(Y(g == lv(j), :)); end
    Sp = Sp / (N - a);
    mS = mean(Sp(:));  rS = mean(Sp, 2);
    den = (k - 1) * (sum(Sp(:) .^ 2) - 2 * k * sum(rS .^ 2) + k ^ 2 * mS ^ 2);
    if den > 0, epsGG = k ^ 2 * (trace(Sp) / k - mS) ^ 2 / den; else, epsGG = 1; end
    epsGG = min(max(epsGG, 1 / (k - 1)), 1);

    fP  = @(F, d1, d2) betainc(d2 ./ (d2 + d1 .* F), d2 / 2, d1 / 2);   % upper tail of F
    p   = fP(F, df1, df2);
    pGG = [p(1); fP(F(2:3), df1(2:3) * epsGG, df2(2:3) * epsGG)];       % no correction for Group
    eta = [ssG / (ssG + ssSG); ssC / (ssC + ssE); ssGC / (ssGC + ssE)]; % partial eta squared

    A.table = table(["Group"; "Condition"; "Group x Condition"], F, df1, df2, p, pGG, eta, ...
        'VariableNames', {'Effect', 'F', 'df1', 'df2', 'p', 'p_GG', 'eta2p'});
    A.eps = epsGG;
end

function [p, t] = welchT(a, b)
% Two-sided Welch t-test (unequal variances); p via betainc with Welch-Satterthwaite df
    va = var(a) / numel(a);
    vb = var(b) / numel(b);
    if va + vb == 0
        if mean(a) == mean(b), t = 0; p = 1; else, t = Inf; p = 0; end
        return
    end
    t  = (mean(a) - mean(b)) / sqrt(va + vb);
    df = (va + vb) ^ 2 / (va ^ 2 / (numel(a) - 1) + vb ^ 2 / (numel(b) - 1));
    p  = betainc(df / (df + t ^ 2), df / 2, 0.5);
end

function pAdj = holmCorrection(p)
% Holm-Bonferroni correction
    [ps, idx] = sort(p(:));
    m = numel(ps);
    pAdj = zeros(m, 1);
    pAdj(idx) = min(1, cummax((m:-1:1)' .* ps));
end

function lightStyle(fig)
% Sfondo bianco dentro e fuori dagli assi, testi e assi neri, griglia grigia
    set(fig, 'Color', 'w', 'InvertHardcopy', 'off');
    ax = findall(fig, 'Type', 'axes');
    for q = 1:numel(ax)
        set(ax(q), 'Color', 'w', 'XColor', 'k', 'YColor', 'k', ...
            'GridColor', [0.7 0.7 0.7], 'GridAlpha', 1);
        ax(q).Title.Color  = 'k';
        ax(q).XLabel.Color = 'k';
        ax(q).YLabel.Color = 'k';
    end
    lg = findall(fig, 'Type', 'legend');
    for q = 1:numel(lg)
        set(lg(q), 'Color', 'w', 'TextColor', 'k');
    end
end

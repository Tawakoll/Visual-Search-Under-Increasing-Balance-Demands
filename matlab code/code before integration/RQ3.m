clear; clc; close all;

roots = {fileparts(mfilename('fullpath')), fullfile(fileparts(mfilename('fullpath')), 'Assignment1'), ...
         pwd, fullfile(pwd, 'Assignment1')};
ok = find(cellfun(@(r) isfile(fullfile(r, 'participants.csv')), roots), 1);
if isempty(ok), error('participants.csv not found. Set rootDir manually.'); end
rootDir = roots{ok};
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
P   = readtable(fullfile(rootDir, 'participants.csv'), 'Delimiter', ';', 'DecimalSeparator', ',', ...
        'TextType', 'string', 'Encoding', 'UTF-8', 'VariableNamingRule', 'preserve');
nP  = height(P);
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

%% ANALYSIS + FIGURES 
varNames  = {'Bells_pct', 'Bells', 'Errors'};
varLabels = {'Correct bells (%)', 'Correct bells (n)', 'Errors (n)'};
varTitles = {'Correct bells (%) by postural condition', ...
             'Number of correct bells by postural condition', ...
             'Number of errors by postural condition'};
pairs = nchoosek(1:4, 2);
pairName = CONDITIONS(pairs(:, 1))' + " vs " + CONDITIONS(pairs(:, 2))';

for v = 1:3
    X = DATA(complete, :, v);                     % same participants for all variables
    n = size(X, 1);

    % Descriptive statistics (all groups pooled)
    desc = table(CONDITIONS', mean(X)', std(X)', median(X)', ...
        'VariableNames', {'Condition', 'Mean', 'SD', 'Median'});
    fprintf('\n===== %s (n = %d) =====\n', varNames{v}, n);
    disp(desc);

    % Repeated-measures ANOVA
    A = rmAnova(X);
    fprintf('RM-ANOVA: F(%d,%d) = %.3f, p = %.4f | Greenhouse-Geisser: eps = %.3f, p = %.4f | partial eta2 = %.3f\n', ...
        A.df1, A.df2, A.F, A.p, A.eps, A.pGG, A.eta2p);

    % Post-hoc: paired t-tests for the 6 pairs + Holm correction
    [pRaw, tStat] = arrayfun(@(j) pairedT(X(:, pairs(j, 1)), X(:, pairs(j, 2))), (1:size(pairs, 1))');
    post = table(pairName, tStat, pRaw, holmCorrection(pRaw), ...
        'VariableNames', {'Pair', 't', 'p_raw', 'p_holm'});
    disp(post);

    writetable(desc, fullfile(outDir, sprintf('RQ3_%s_descriptives.csv', varNames{v})));
    writetable(post, fullfile(outDir, sprintf('RQ3_%s_posthoc.csv', varNames{v})));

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

%% CONTROL: mean % correct per group and condition
G = cell2mat(arrayfun(@(g) mean(DATA(GRP == g, :, 1), 1, 'omitnan'), groups', 'UniformOutput', false));
fprintf('\nMean Bells_pct by group and condition:\n');
disp(array2table(G, 'RowNames', cellstr(groups), 'VariableNames', cellstr(CONDITIONS)));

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

function A = rmAnova(X)
% One-way repeated-measures ANOVA (X: n subjects x k conditions).
% p-values from the F distribution via betainc (no toolbox needed).
    [n, k] = size(X);
    gm   = mean(X(:));
    ssC  = n * sum((mean(X, 1) - gm) .^ 2);           % between conditions
    ssS  = k * sum((mean(X, 2) - gm) .^ 2);           % between subjects
    ssE  = sum((X(:) - gm) .^ 2) - ssC - ssS;         % error (condition x subject)
    df1  = k - 1;  df2 = (k - 1) * (n - 1);
    if ssE <= 0, F = 0; else, F = (ssC / df1) / (ssE / df2); end
    fP   = @(F, d1, d2) betainc(d2 / (d2 + d1 * F), d2 / 2, d1 / 2);   % upper tail of F

    % Greenhouse-Geisser epsilon (sphericity correction)
    C = cov(X);  m = mean(C(:));  rm = mean(C, 2);
    den = (k - 1) * (sum(C(:) .^ 2) - 2 * k * sum(rm .^ 2) + k ^ 2 * m ^ 2);
    if den > 0, eps = k ^ 2 * (trace(C) / k - m) ^ 2 / den; else, eps = 1; end
    eps = min(max(eps, 1 / (k - 1)), 1);

    A = struct('F', F, 'df1', df1, 'df2', df2, 'p', fP(F, df1, df2), ...
               'eps', eps, 'pGG', fP(F, df1 * eps, df2 * eps), 'eta2p', ssC / (ssC + ssE));
end

function [p, t] = pairedT(a, b)
% Two-sided paired t-test; p-value from the t distribution via betainc.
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

function pAdj = holmCorrection(p)
% Holm-Bonferroni correction
    [ps, idx] = sort(p(:));
    m = numel(ps);
    pAdj = zeros(m, 1);
    pAdj(idx) = min(1, cummax((m:-1:1)' .* ps));
end

clear; clc; close all;

rootDir = '';
scriptDir = fileparts(mfilename('fullpath'));
candidates = {scriptDir, fullfile(scriptDir, 'Assignment1'), pwd, fullfile(pwd, 'Assignment1')};
for q = 1:numel(candidates)
    if isfile(fullfile(candidates{q}, 'participants.csv'))
        rootDir = candidates{q};
        break
    end
end
if isempty(rootDir)
    error(['participants.csv not found. Set rootDir manually at the top of the ' ...
           'script (full path of the Assignment1 folder).']);
end
fprintf('Using data folder: %s\n', rootDir);

bellDir    = fullfile(rootDir, 'BELL_TEST');
partFile   = fullfile(rootDir, 'participants.csv');
outDir     = fullfile(rootDir, 'results_RQ3');
N_TARGETS  = 35;                                    % target bells per trial
CONDITIONS = ["ST" "AP" "ML" "FO"];
if ~exist(outDir, 'dir'), mkdir(outDir); end

%% DATA
% participants.csv: ';' separated, decimal comma, UTF-8 with BOM
P = readtable(partFile, 'Delimiter', ';', 'DecimalSeparator', ',', ...
    'TextType', 'string', 'Encoding', 'UTF-8', 'VariableNamingRule', 'preserve');
nP = height(P);

% Arrays (participant x condition x variable): 1 = % correct, 2 = n correct, 3 = errors
DATA = nan(nP, 4, 3);
ORD  = nan(nP, 4);              % presentation order of each condition
GRP  = strings(nP, 1);
PID  = strings(nP, 1);

for i = 1:nP
    PID(i) = strtrim(P.Participant_ID(i));
    GRP(i) = upper(strtrim(P.Group(i)));

    scoreFile = fullfile(bellDir, PID(i), 'bell_Scores.csv');
    if ~isfile(scoreFile)
        warning('File %s not found, skipping %s', scoreFile, PID(i));
        continue
    end
    S = readScores(scoreFile);

    % Trial where Dual_1 starts: groups A and B -> 14; group C -> 2
    if GRP(i) == "C", startTrial = 2; else, startTrial = 14; end

    for k = 1:4
        cond = upper(strtrim(P.(sprintf('Dual_%d', k))(i)));
        c = find(CONDITIONS == cond, 1);
        if isempty(c)
            warning('%s: condition "%s" not recognized', PID(i), cond);
            continue
        end
        trial = startTrial + k - 1;
        r = find(S.Trial == trial, 1);
        if isempty(r) || isnan(S.N_Bells_40s(r))
            warning('%s: trial %d (%s) has no valid score, excluded from paired analysis', ...
                PID(i), trial, cond);
            continue
        end
        bells  = S.N_Bells_40s(r);
        errors = S.N_Errors_40s(r);
        DATA(i, c, 1) = 100 * bells / N_TARGETS;
        DATA(i, c, 2) = bells;
        DATA(i, c, 3) = errors;
        ORD(i, c)     = k;
    end
end

complete = all(~isnan(DATA(:, :, 1)), 2);   % participants with all 4 conditions
fprintf('Participants in list: %d\n', nP);
fprintf('Participants with all 4 conditions: %d\n', sum(complete));

% Table to save
T = table();
for c = 1:4
    Tc = table(PID, GRP, repmat(CONDITIONS(c), nP, 1), ORD(:, c), ...
        DATA(:, c, 1), DATA(:, c, 2), DATA(:, c, 3), ...
        'VariableNames', {'Participant','Group','Condition','Order', ...
                          'Bells_pct','Bells','Errors'});
    T = [T; Tc]; %#ok<AGROW>
end
T = T(~isnan(T.Bells), :);
writetable(T, fullfile(outDir, 'RQ3_long_table.csv'));

%% ANALYSIS
varNames  = {'Bells_pct', 'Bells', 'Errors'};
varLabels = {'Correct bells (%)', 'Correct bells (n)', 'Errors (n)'};
varTitles = {'Correct bells (%) by postural condition', ...
             'Number of correct bells by postural condition', ...
             'Number of errors by postural condition'};

for v = 1:3
    X = DATA(complete, :, v);             % same participants for all variables
    n = size(X, 1);
    k = numel(CONDITIONS);

    % --- Descriptive statistics
    desc = table(CONDITIONS', mean(X)', std(X)', median(X)', repmat(n, k, 1), ...
        'VariableNames', {'Condition', 'Mean', 'SD', 'Median', 'n'});
    fprintf('\n===== %s (n = %d) =====\n', varNames{v}, n);
    disp(desc);

    % --- Friedman test
    [chi2, pF, W] = friedmanTest(X);
    fprintf('Friedman: chi2(%d) = %.3f, p = %.4f, Kendall W = %.3f\n', k - 1, chi2, pF, W);

    % --- Post-hoc: paired Wilcoxon + Holm correction
    pairs = nchoosek(1:k, 2);
    nPairs = size(pairs, 1);
    pairName = strings(nPairs, 1);
    pRaw = nan(nPairs, 1);
    for j = 1:nPairs
        a = pairs(j, 1); b = pairs(j, 2);
        pairName(j) = CONDITIONS(a) + " vs " + CONDITIONS(b);
        pRaw(j) = signRankTest(X(:, a), X(:, b));
    end
    pHolm = holmCorrection(pRaw);
    post = table(pairName, pRaw, pHolm, 'VariableNames', {'Pair', 'p_raw', 'p_holm'});
    disp(post);

    writetable(desc, fullfile(outDir, sprintf('RQ3_%s_descriptives.csv', varNames{v})));
    writetable(post, fullfile(outDir, sprintf('RQ3_%s_posthoc.csv', varNames{v})));

    % --- Figure 1: boxplot + individual data points
    fig1 = figure('Color', 'w', 'Position', [100 100 560 450]); hold on;
    drawBoxplot(X, cellstr(CONDITIONS));
    rng(0);
    for c = 1:k
        scatter(c + 0.24 * (rand(n, 1) - 0.5), X(:, c), 18, [0 0.447 0.741], ...
            'filled', 'MarkerFaceAlpha', 0.5);
    end
    plot(1:k, mean(X), 'd', 'MarkerFaceColor', 'k', 'MarkerEdgeColor', 'k');
    xlabel('Postural condition'); ylabel(varLabels{v});
    title({[ varTitles{v}], ...
           sprintf('n = %d, Friedman p = %.3f', n, pF)});
    grid on; box off;
    print(fig1, fullfile(outDir, sprintf( varNames{v})), '-dpng', '-r300');

    % --- Figure 2: paired lines per participant
    fig2 = figure('Color', 'w', 'Position', [100 100 560 450]); hold on;
    for i = 1:n
        plot(1:k, X(i, :), '-', 'Color', [0.6 0.6 0.6 0.4], 'LineWidth', 0.8);
    end
    h = errorbar(1:k, mean(X), std(X), 'ko-', 'LineWidth', 2, 'CapSize', 8, ...
        'MarkerFaceColor', 'k');
    xticks(1:k); xticklabels(CONDITIONS); xlim([0.5 k + 0.5]);
    xlabel('Postural condition'); ylabel(varLabels{v});
    legend(h, 'Mean \pm SD', 'Location', 'best'); legend boxoff;
    title({[varTitles{v}]});
    grid on; box off;
    print(fig2, fullfile(outDir, sprintf('RQ3_%s_paired.png', varNames{v})), '-dpng', '-r300');
end

%% CONTROL ANALYSES
% Effect of presentation order (possible learning or fatigue)
pct = DATA(:, :, 1);
fprintf('\nPerformance (%%) by presentation order:\n');
for k = 1:4
    vals = pct(ORD == k);
    fprintf('  Order %d: mean = %.2f, SD = %.2f (n = %d)\n', ...
        k, mean(vals, 'omitnan'), std(vals, 'omitnan'), sum(~isnan(vals)));
end

% Mean per group and condition
fprintf('\nMean Bells_pct by group and condition:\n');
groups = ["A" "B" "C"];
G = nan(numel(groups), 4);
for g = 1:numel(groups)
    G(g, :) = mean(pct(GRP == groups(g), :), 1, 'omitnan');
end
disp(array2table(G, 'RowNames', cellstr(groups), ...
    'VariableNames', cellstr(CONDITIONS)));

%% LOCAL FUNCTIONS
function S = readScores(f)
% Robust reader for bell_Scores.csv:
%  - ';' separator, UTF-8 BOM
%  - zero-padded trials ("01"), text "Nan" entries, empty trailing rows/columns
    opts = detectImportOptions(f, 'Delimiter', ';', 'Encoding', 'UTF-8');
    numVars = {'Trial', 'N_Bells_40s', 'N_Errors_40s'};
    opts = setvartype(opts, numVars, 'double');
    opts = setvaropts(opts, numVars, 'TreatAsMissing', {'Nan', 'NaN', 'nan', ''});
    S = readtable(f, opts);
    S = S(:, numVars);
    S = S(~isnan(S.Trial), :);              % drop empty trailing rows
end

function r = tiedRank(x)
% Ranks with ties averaged (replacement for tiedrank). Returns a row vector.
    x = round(x(:)', 9);                    % avoid floating-point false non-ties
    [xs, idx] = sort(x);
    n = numel(x);
    r = zeros(1, n);
    i = 1;
    while i <= n
        j = i;
        while j < n && xs(j + 1) == xs(i), j = j + 1; end
        r(idx(i:j)) = (i + j) / 2;
        i = j + 1;
    end
end

function [chi2, p, W] = friedmanTest(X)
% Friedman test with tie correction (replacement for friedman).
% X: n subjects x k conditions. W = Kendall's coefficient of concordance.
    [n, k] = size(X);
    R = zeros(n, k);
    for i = 1:n
        R(i, :) = tiedRank(X(i, :));
    end
    Rj  = sum(R, 1);
    num = (k - 1) * sum((Rj - n * (k + 1) / 2) .^ 2);
    den = sum(R(:) .^ 2) - n * k * (k + 1) ^ 2 / 4;
    if den <= 0
        chi2 = 0; p = 1; W = 0; return
    end
    chi2 = num / den;
    p = gammainc(chi2 / 2, (k - 1) / 2, 'upper');   % chi-square upper tail
    W = chi2 / (n * (k - 1));
end

function p = signRankTest(a, b)
% Two-sided paired Wilcoxon signed-rank test (replacement for signrank).
% Normal approximation with tie and continuity correction.
    d = a(:) - b(:);
    d = d(abs(d) > 1e-9);                   % discard zero differences
    n = numel(d);
    if n == 0, p = 1; return; end
    ad = round(abs(d), 9);
    r = tiedRank(ad)';
    Wplus = sum(r(d > 0));
    mu = n * (n + 1) / 4;
    tieTerm = 0;
    for u = unique(ad)'
        t = sum(ad == u);
        tieTerm = tieTerm + (t ^ 3 - t);
    end
    sigma2 = n * (n + 1) * (2 * n + 1) / 24 - tieTerm / 48;
    z = max((abs(Wplus - mu) - 0.5) / sqrt(sigma2), 0);
    p = erfc(z / sqrt(2));                  % two-sided p-value
end

function pAdj = holmCorrection(p)
% Holm-Bonferroni correction
    p = p(:);
    m = numel(p);
    [ps, idx] = sort(p);
    adj = zeros(m, 1);
    runMax = 0;
    for r = 1:m
        runMax = max(runMax, (m - r + 1) * ps(r));
        adj(r) = min(1, runMax);
    end
    pAdj = zeros(m, 1);
    pAdj(idx) = adj;
end

function drawBoxplot(X, labels)
% Simple boxplot (replacement for boxplot): median, quartiles, 1.5*IQR whiskers.
    k = size(X, 2);
    w = 0.25;
    for c = 1:k
        x = sort(X(~isnan(X(:, c)), c));
        q1 = quantileSorted(x, 0.25);
        q2 = quantileSorted(x, 0.50);
        q3 = quantileSorted(x, 0.75);
        iqr = q3 - q1;
        lo = min(x(x >= q1 - 1.5 * iqr));
        hi = max(x(x <= q3 + 1.5 * iqr));
        patch([c-w c+w c+w c-w], [q1 q1 q3 q3], [0.85 0.9 1], 'EdgeColor', 'k');
        plot([c-w c+w], [q2 q2], 'k-', 'LineWidth', 2);
        plot([c c], [lo q1], 'k-');          plot([c c], [q3 hi], 'k-');
        plot([c-w/2 c+w/2], [lo lo], 'k-');  plot([c-w/2 c+w/2], [hi hi], 'k-');
        out = x(x < lo | x > hi);
        if ~isempty(out), plot(c * ones(size(out)), out, 'r+'); end
    end
    xticks(1:k); xticklabels(labels); xlim([0.5 k + 0.5]);
end

function q = quantileSorted(xs, p)
% Quantile by linear interpolation on an already sorted vector.
    n = numel(xs);
    pos = p * (n - 1) + 1;
    lo = floor(pos); hi = ceil(pos);
    q = xs(lo) + (pos - lo) * (xs(hi) - xs(lo));
end
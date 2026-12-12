clear; clc; close all;

roots = {fileparts(mfilename('fullpath')), fullfile(fileparts(mfilename('fullpath')), 'Assignment1'), ...
         pwd, fullfile(pwd, 'Assignment1')};
ok = find(cellfun(@(r) isfile(fullfile(r, 'participants.csv')), roots), 1);
if isempty(ok), error('participants.csv not found. Set rootDir manually.'); end
rootDir = roots{ok};
fprintf('Using data folder: %s\n', rootDir);

outDir = fullfile(rootDir, 'results_RQ4');
if ~exist(outDir, 'dir'), mkdir(outDir); end

T_WINDOW_MS = 40000;                              % analysis window (first 40 s)
CHI         = 5.991;                              % chi-square, 95% confidence, 2 DOF
CONDITIONS  = ["ST" "AP" "ML" "FO"];
groups      = ["A" "B" "C"];
grpColors   = [0 0.447 0.741; 0.850 0.325 0.098; 0.929 0.694 0.125];
grpMarkers  = {'o', 's', 'd'};
grpOffsets  = [-0.12 0 0.12];

varNames  = {'RMS_AP', 'RMS_ML', 'Area95', 'JERK'};
varLabels = {'RMS AP (m/s^2)', 'RMS ML (m/s^2)', '95% ellipse area (m^2/s^4)', 'JERK (m^2/s^5)'};
varTitles = {'Trunk RMS acceleration (AP) by postural condition', ...
             'Trunk RMS acceleration (ML) by postural condition', ...
             '95% AP-ML ellipse area by postural condition', ...
             'Trunk JERK by postural condition'};
LOG_VARS  = [false false true true];              % log10 transform before the tests

%% DATA
P   = readtable(fullfile(rootDir, 'participants.csv'), 'Delimiter', ';', 'DecimalSeparator', ',', ...
        'TextType', 'string', 'Encoding', 'UTF-8', 'VariableNamingRule', 'preserve');
nP  = height(P);
GRP = upper(strtrim(P.Group));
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

pairs    = nchoosek(1:4, 2);
pairName = CONDITIONS(pairs(:, 1))' + " vs " + CONDITIONS(pairs(:, 2))';
omnibus  = table();                               % summary of omnibus tests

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

    % Figure: mean +/- SD per group across postural conditions
    fig = figure('Color', 'w', 'Position', [100 100 700 450]); hold on;
    h = gobjects(numel(groups), 1);
    for g = 1:numel(groups)
        Xg = X(Gc == groups(g), :);
        if isempty(Xg), continue; end
        h(g) = errorbar((1:4) + grpOffsets(g), mean(Xg, 1), std(Xg, 0, 1), ['-' grpMarkers{g}], ...
            'Color', grpColors(g, :), 'LineWidth', 1.8, 'CapSize', 6, ...
            'MarkerSize', 7, 'MarkerFaceColor', grpColors(g, :));
    end
    xticks(1:4); xticklabels(CONDITIONS); xlim([0.5 4.5]);
    xlabel('Postural condition'); ylabel(varLabels{v});
    valid = isgraphics(h);
    legend(h(valid), grpLabels(valid), 'Location', 'best'); legend boxoff;
    title({varTitles{v}});
    grid on; box off;
    print(fig, fullfile(outDir, sprintf('RQ4_%s_groups.png', varNames{v})), '-dpng', '-r300');

    XALL{v} = X; %#ok<SAGROW>
end

writetable(omnibus, fullfile(outDir, 'RQ4_omnibus_tests.csv'));
disp(omnibus);

%% FIGURE: pooled groups, individual participants (grey) + mean +/- SD (black)
fig = figure('Color', 'w', 'Position', [100 100 1100 700]);
for v = 1:4
    if numel(XALL) < v || isempty(XALL{v}), continue; end
    X = XALL{v};
    subplot(2, 2, v); hold on;
    plot(1:4, X', '-', 'Color', [0.75 0.75 0.75]);
    errorbar(1:4, mean(X), std(X), '-ks', 'LineWidth', 2, 'CapSize', 8, 'MarkerFaceColor', 'k');
    xticks(1:4); xticklabels(CONDITIONS); xlim([0.5 4.5]);
    xlabel('Postural condition'); ylabel(varLabels{v});
    title(sprintf('%s (n = %d)', strrep(varNames{v}, '_', ' '), size(X, 1)));
    grid on; box off;
end
print(fig, fullfile(outDir, 'RQ4_pooled_individuals.png'), '-dpng', '-r300');

%% LOCAL FUNCTIONS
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

function pAdj = holmCorrection(p)
% Holm-Bonferroni correction
    [ps, idx] = sort(p(:));
    m = numel(ps);
    pAdj = zeros(m, 1);
    pAdj(idx) = min(1, cummax((m:-1:1)' .* ps));
end

%% Proof of Concept: Video-Touchscreen Synchronization & Handedness Analysis
clear; clc; close all;

% =========================================================================
% 1. CONFIGURATION: Your 3 proof-of-concept trials
% =========================================================================
participantsFile = 'participants.csv';
screenMidX = 960.0; % Horizontal midline of 1920x1080 touchscreen (px)

% Set manualFrame = NaN to auto-detect the 1st touch peak,
% OR enter the exact video frame number of the 1st touch (e.g., 95).
trials(1) = struct('ID', 'S18', 'poseFile', './MOCAP_DATA/S18_13/pose_keypoints_S18_13_filtered.csv', ...
                   'touchFile', './BELL_TEST/S18/S18_13_touches.csv', 'manualFrame', 100);
trials(2) = struct('ID', 'S17', 'poseFile', './MOCAP_DATA/S17_01/pose_keypoints_S17_01_filtered.csv', ...
                   'touchFile', './BELL_TEST/S17/S17_01_touches.csv', 'manualFrame', 200);
trials(3) = struct('ID', 'S16', 'poseFile', './MOCAP_DATA/S16_13/pose_keypoints_S16_13_filtered.csv', ...
                   'touchFile', './BELL_TEST/S16/S16_13_touches.csv', 'manualFrame', 75);

% Load participants.csv simply
partTable = readtable(participantsFile, 'Delimiter', ';');

% Counters for pooled Right-Handed vs. Left-Handed summary
% Columns: [LeftSide_LH, LeftSide_RH, RightSide_LH, RightSide_RH]
pooledRH = [0, 0, 0, 0];
pooledLH = [0, 0, 0, 0];

% =========================================================================
% 2. LOOP OVER THE 3 TRIALS
% =========================================================================
for k = 1:length(trials)
    pid = trials(k).ID;
    pose = readtable(trials(k).poseFile);
    touches = readtable(trials(k).touchFile);

    % --- A. Keep only actual touch events (evento 3 = hit, 4 = error) ---
    touches = touches(ismember(touches.evento, [3, 4]), :);
    tTouch = touches.t_ms / 1000.0;
    tTouch1 = tTouch(1); % First touch timestamp (s)

    % --- B. Clean wrist trajectories (keep participant on right side & good confidence) ---
    validSubj = (pose.nose_x > 1350) & (pose.nose_confidence > 0.35);

    okL = validSubj & (pose.left_wrist_confidence > 0.35);
    okR = validSubj & (pose.right_wrist_confidence > 0.35);

    lwX = NaN(height(pose), 1); lwY = NaN(height(pose), 1);
    rwX = NaN(height(pose), 1); rwY = NaN(height(pose), 1);
    lwX(okL) = pose.left_wrist_x(okL);  lwY(okL) = pose.left_wrist_y(okL);
    rwX(okR) = pose.right_wrist_x(okR); rwY(okR) = pose.right_wrist_y(okR);

    % Interpolate short gaps (up to 24 frames = ~2 s)
    lwX = fillmissing(lwX, 'linear', 'MaxGap', 24, 'EndValues', 'none');
    lwY = fillmissing(lwY, 'linear', 'MaxGap', 24, 'EndValues', 'none');
    rwX = fillmissing(rwX, 'linear', 'MaxGap', 24, 'EndValues', 'none');
    rwY = fillmissing(rwY, 'linear', 'MaxGap', 24, 'EndValues', 'none');

    % --- C. Adaptive resting baseline (lowest 25% of each wrist's own Y) ---
    validLY = sort(lwY(~isnan(lwY)));
    q25L = validLY(max(1, round(0.25 * numel(validLY))));
    lwRest = [median(lwX(lwY <= q25L), 'omitnan'), median(lwY(lwY <= q25L), 'omitnan')];

    validRY = sort(rwY(~isnan(rwY)));
    q25R = validRY(max(1, round(0.25 * numel(validRY))));
    rwRest = [median(rwX(rwY <= q25R), 'omitnan'), median(rwY(rwY <= q25R), 'omitnan')];

    lwReach = hypot(lwX - lwRest(1), lwY - lwRest(2));
    rwReach = hypot(rwX - rwRest(1), rwY - rwRest(2));
    maxReach = movmean(max(lwReach, rwReach, 'omitnan'), 3);

    % --- D. Synchronize video time to the 1st touch ---
    if ~isnan(trials(k).manualFrame)
        [~, idxSync] = min(abs(pose.frame - trials(k).manualFrame));
        syncLabel = sprintf('Manual frame %d', pose.frame(idxSync));
    else
        pk = islocalmax(maxReach, 'MinProminence', 150, 'MinSeparation', 5);
        idxSync = find(pk, 1, 'first');
        if isempty(idxSync), [~, idxSync] = max(maxReach); end
        syncLabel = sprintf('Auto peak at frame %d', pose.frame(idxSync));
    end

    tVideo1 = pose.time_s(idxSync);
    offset = tVideo1 - tTouch1;
    tPoseSync = pose.time_s - offset;

    % --- E. Classify each touch by Screen Side & Active Hand ---
    lwAtTouch = interp1(tPoseSync, lwReach, tTouch, 'linear', NaN);
    rwAtTouch = interp1(tPoseSync, rwReach, tTouch, 'linear', NaN);

    isLeftScreen = touches.x_px < screenMidX;
    isKnown      = ~isnan(lwAtTouch) & ~isnan(rwAtTouch);
    isLeftHand   = isKnown & (lwAtTouch > rwAtTouch);
    isRightHand  = isKnown & (rwAtTouch >= lwAtTouch);
    isUnknown    = ~isKnown;

    % Counts per side
    L_LH = sum(isLeftScreen & isLeftHand);
    L_RH = sum(isLeftScreen & isRightHand);
    L_Unk = sum(isLeftScreen & isUnknown);
    L_tot = sum(isLeftScreen);

    R_LH = sum(~isLeftScreen & isLeftHand);
    R_RH = sum(~isLeftScreen & isRightHand);
    R_Unk = sum(~isLeftScreen & isUnknown);
    R_tot = sum(~isLeftScreen);

    % --- F. Lookup ground-truth handedness & print results ---
    pIdx = find(strcmp(string(partTable.Participant_ID), pid), 1);
    gtHand = string(partTable.Handedness(pIdx));
    lqRaw = partTable.LateralityQuotient(pIdx);
    if isnumeric(lqRaw)
        gtLQ = lqRaw;
    else
        gtLQ = str2double(strrep(string(lqRaw), ',', '.'));
    end

    fprintf('\n====================================================================\n');
    fprintf('Participant %s | Ground Truth: %s (LQ = %.1f)\n', pid, gtHand, gtLQ);
    fprintf('Sync: %s -> Offset = %+.3f s\n', syncLabel, offset);
    fprintf('--------------------------------------------------------------------\n');
    fprintf('Left Side  (n=%2d): Left Hand = %5.1f%% (%d) | Right Hand = %5.1f%% (%d) | Unknown = %d\n', ...
            L_tot, 100*L_LH/max(L_tot,1), L_LH, 100*L_RH/max(L_tot,1), L_RH, L_Unk);
    fprintf('Right Side (n=%2d): Left Hand = %5.1f%% (%d) | Right Hand = %5.1f%% (%d) | Unknown = %d\n', ...
            R_tot, 100*R_LH/max(R_tot,1), R_LH, 100*R_RH/max(R_tot,1), R_RH, R_Unk);

    if gtHand == "Right-handed"
        pooledRH = pooledRH + [L_LH, L_RH, R_LH, R_RH];
    elseif gtHand == "Left-handed"
        pooledLH = pooledLH + [L_LH, L_RH, R_LH, R_RH];
    end

    % --- G. Diagnostic plot to verify 1st-touch alignment ---
    figure('Name', sprintf('Sync Check: %s', pid), 'Position', [100, 100, 1000, 350]);
    hold on; grid on;
    plot(tPoseSync, lwReach, 'b-', 'LineWidth', 1.3, 'DisplayName', 'Left Wrist Reach');
    plot(tPoseSync, rwReach, 'r-', 'LineWidth', 1.3, 'DisplayName', 'Right Wrist Reach');
    xline(tTouch1, 'g--', 'LineWidth', 2, 'DisplayName', '1st Touch (Sync Anchor)');
    for i = 2:length(tTouch)
        xline(tTouch(i), 'k:', 'HandleVisibility', 'off');
    end
    xlabel('Synchronized Time (s)');
    ylabel('Wrist Reach from Rest (px)');
    title(sprintf('%s (%s) — Offset = %+.3f s', pid, gtHand, offset));
    legend('Location', 'best');
end

% =========================================================================
% 3. POOLED SUMMARY BY HANDEDNESS GROUP
% =========================================================================
fprintf('\n================ POOLED SUMMARY ================\n');
if sum(pooledRH) > 0
    fprintf('Right-Handed Group:\n');
    fprintf('  Left Side : Left Hand = %5.1f%% | Right Hand = %5.1f%%\n', ...
            100*pooledRH(1)/max(pooledRH(1)+pooledRH(2),1), 100*pooledRH(2)/max(pooledRH(1)+pooledRH(2),1));
    fprintf('  Right Side: Left Hand = %5.1f%% | Right Hand = %5.1f%%\n', ...
            100*pooledRH(3)/max(pooledRH(3)+pooledRH(4),1), 100*pooledRH(4)/max(pooledRH(3)+pooledRH(4),1));
end
if sum(pooledLH) > 0
    fprintf('Left-Handed Group:\n');
    fprintf('  Left Side : Left Hand = %5.1f%% | Right Hand = %5.1f%%\n', ...
            100*pooledLH(1)/max(pooledLH(1)+pooledLH(2),1), 100*pooledLH(2)/max(pooledLH(1)+pooledLH(2),1));
    fprintf('  Right Side: Left Hand = %5.1f%% | Right Hand = %5.1f%%\n', ...
            100*pooledLH(3)/max(pooledLH(3)+pooledLH(4),1), 100*pooledLH(4)/max(pooledLH(3)+pooledLH(4),1));
end

%% Load data from each participant
% clear all; clc; close all;
dataPath = './Team9';

% 1. Get a list of all items, filter for directories, and remove '.' and '..'
participants = dir(dataPath);
participants = participants([participants.isdir] & ~ismember({participants.name}, {'.', '..'}));

% Initialize a structure array to hold all organized data
allData = struct();

% 2. Loop through each participant folder
for p = 1:length(participants)
    participantName = participants(p).name;
    participantFolder = fullfile(dataPath, participantName);
    
    % 3. Find files containing 'EC' and 'EO' in their names
    ecFiles = dir(fullfile(participantFolder, '*EC*.csv'));
    eoFiles = dir(fullfile(participantFolder, '*EO*.csv'));
    
    % 4. Read the EC files using readtable
    ecTables = cell(1, length(ecFiles)); % Pre-allocate cell array
    for i = 1:length(ecFiles)
        filePath = fullfile(participantFolder, ecFiles(i).name);
        ecTables{i} = readtable(filePath);
    end
    
    % 5. Read the EO files using readtable
    eoTables = cell(1, length(eoFiles));
    for i = 1:length(eoFiles)
        filePath = fullfile(participantFolder, eoFiles(i).name);
        eoTables{i} = readtable(filePath);
    end
    
    % 6. Store everything neatly in the structure
    allData(p).ParticipantID = participantName;
    allData(p).EC_Data = ecTables;
    allData(p).EO_Data = eoTables;
    
    % Print progress to the command window
    fprintf('Loaded data for %s: %d EC files, %d EO files.\n', participantName, length(ecFiles), length(eoFiles));
end

%% Clean data for S19 EO2 and EO3 (big spikes)
for p = 1:length(allData)
    if strcmp(allData(p).ParticipantID, 'S19')
        % EO Trial 2: Cut spike at the right border (keep 0 to 57.4 s)
        t_eo2 = allData(p).EO_Data{2}.t_ms / 1000;
        allData(p).EO_Data{2} = allData(p).EO_Data{2}(t_eo2 <= 57.4, :);

        % EO Trial 3: Cut spike & posture shift at the left border (keep 16.0 to 60.0 s)
        t_eo3 = allData(p).EO_Data{3}.t_ms / 1000;
        allData(p).EO_Data{3} = allData(p).EO_Data{3}(t_eo3 >= 16.0, :);
    end
end

%% Visualize Individual Trials: Time-Series and AP-ML Ellipses
dt = 0.033;        % Time step in seconds based on 33ms sampling
T_ref = 60;        % Reference trial duration (s) for JERK normalization (set to 1 for JERK/s rate)
chi_val = 5.991;   % Chi-square scale factor for 95% confidence (2 DOF)
chi_sqrt = sqrt(chi_val); % Approx 2.4478

for p = 1:length(allData)
    participantName = allData(p).ParticipantID;
    
    % ==========================================
    % 1. DETERMINE GLOBAL LIMITS FOR NORMALIZATION
    % ==========================================
    max_acc = 0;
    max_time = 0;
    all_trials = [allData(p).EC_Data, allData(p).EO_Data];
    
    for i = 1:length(all_trials)
        data = all_trials{i};
        ml_c = data.acc_ml - mean(data.acc_ml);
        ap_c = data.acc_ap - mean(data.acc_ap);
        t_sec = data.t_ms / 1000;
        
        % Find the absolute maximum acceleration across AP and ML
        max_acc = max([max_acc, max(abs(ml_c)), max(abs(ap_c))]);
        max_time = max([max_time, max(t_sec)]);
    end
    
    % Add a 10% padding buffer to the axis limits for clean plotting
    max_acc = max_acc * 1.1; 
    
    % ==========================================
    % 2. PLOT 1: ACCELERATION OSCILLATIONS OVER TIME
    % ==========================================
    figure('Name', sprintf('Time-Series Oscillations: Participant %s', participantName), ...
           'Position', [50, 450, 1400, 400]);
    
    % EC Trials (Top Row)
    for i = 1:length(allData(p).EC_Data)
        subplot(2, 3, i); hold on; grid on;
        data = allData(p).EC_Data{i};
        t_sec = data.t_ms / 1000;
        
        plot(t_sec, data.acc_ml - mean(data.acc_ml), 'r', 'LineWidth', 1);
        plot(t_sec, data.acc_ap - mean(data.acc_ap), 'b', 'LineWidth', 1);
        
        ylim([-max_acc, max_acc]); xlim([0, max_time]);
        title(sprintf('EC Trial %d', i));
        xlabel('Time (s)'); ylabel('Acceleration (m/s^2)');
        if i == 1, legend('ML Accel', 'AP Accel', 'Location', 'best'); end
    end
    
    % EO Trials (Bottom Row)
    for i = 1:length(allData(p).EO_Data)
        subplot(2, 3, i + 3); hold on; grid on;
        data = allData(p).EO_Data{i};
        t_sec = data.t_ms / 1000;
        
        plot(t_sec, data.acc_ml - mean(data.acc_ml), 'r', 'LineWidth', 1);
        plot(t_sec, data.acc_ap - mean(data.acc_ap), 'b', 'LineWidth', 1);
        
        ylim([-max_acc, max_acc]); xlim([0, max_time]);
        title(sprintf('EO Trial %d', i));
        xlabel('Time (s)'); ylabel('Acceleration (m/s^2)');
    end
    sgtitle(sprintf('Acceleration Oscillations: Participant %s', participantName), 'FontSize', 14, 'FontWeight', 'bold');
    
    % ==========================================
    % 3. PLOT 2: AP-ML DISTRIBUTION & 95% ELLIPSES
    % ==========================================
    figure('Name', sprintf('AP-ML Distributions: Participant %s', participantName), ...
           'Position', [50, 50, 1400, 800]);
    
    % EC Trials (Top Row)
    for i = 1:length(allData(p).EC_Data)
        subplot(2, 3, i); hold on; grid on; axis equal;
        data = allData(p).EC_Data{i};
        
        ml_c = data.acc_ml - mean(data.acc_ml);
        ap_c = data.acc_ap - mean(data.acc_ap);
        
        scatter(ml_c, ap_c, 10, 'r', 'filled', 'MarkerFaceAlpha', 0.5);
        
        C = cov(ml_c, ap_c);
        [eigVec, eigVal] = eig(C);
        
        ec_area = pi * chi_val * sqrt(eigVal(1,1) * eigVal(2,2));
        
        theta = linspace(0, 2*pi, 100);
        ellipse_pts = eigVec * (chi_sqrt * sqrt(eigVal) * [cos(theta); sin(theta)]);
        plot(ellipse_pts(1,:), ellipse_pts(2,:), 'k-', 'LineWidth', 1.5);
        
        d_ml = diff(data.acc_ml) / dt;
        d_ap = diff(data.acc_ap) / dt;
        T_trial = length(d_ml) * dt;
        ec_jerk = (0.5 * sum((d_ap.^2 + d_ml.^2) * dt)) * (T_ref / T_trial);
        
        rms_ml = sqrt(mean(ml_c.^2));
        rms_ap = sqrt(mean(ap_c.^2));
        
        % Normalize limits
        xlim([-max_acc, max_acc]); ylim([-max_acc, max_acc]);
        
        title(sprintf('EC Trial %d (T=%.1fs)\nArea: %.4f | JERK: %.2f\nRMS ML: %.4f | RMS AP: %.4f', ...
            i, T_trial, ec_area, ec_jerk, rms_ml, rms_ap));
        xlabel('ML Acceleration (m/s^2)'); 
        if i == 1, ylabel('AP Acceleration (m/s^2)'); end
    end
    
    % EO Trials (Bottom Row)
    for i = 1:length(allData(p).EO_Data)
        subplot(2, 3, i + 3); hold on; grid on; axis equal;
        data = allData(p).EO_Data{i};
        
        ml_c = data.acc_ml - mean(data.acc_ml);
        ap_c = data.acc_ap - mean(data.acc_ap);
        
        scatter(ml_c, ap_c, 10, 'b', 'filled', 'MarkerFaceAlpha', 0.5);
        
        C = cov(ml_c, ap_c);
        [eigVec, eigVal] = eig(C);
        
        eo_area = pi * chi_val * sqrt(eigVal(1,1) * eigVal(2,2));
        
        theta = linspace(0, 2*pi, 100);
        ellipse_pts = eigVec * (chi_sqrt * sqrt(eigVal) * [cos(theta); sin(theta)]);
        plot(ellipse_pts(1,:), ellipse_pts(2,:), 'k-', 'LineWidth', 1.5);
        
        d_ml = diff(data.acc_ml) / dt;
        d_ap = diff(data.acc_ap) / dt;
        T_trial = length(d_ml) * dt;
        eo_jerk = (0.5 * sum((d_ap.^2 + d_ml.^2) * dt)) * (T_ref / T_trial);
        
        rms_ml = sqrt(mean(ml_c.^2));
        rms_ap = sqrt(mean(ap_c.^2));
        
        % Normalize limits
        xlim([-max_acc, max_acc]); ylim([-max_acc, max_acc]);
        
        title(sprintf('EO Trial %d (T=%.1fs)\nArea: %.4f | JERK: %.2f\nRMS ML: %.4f | RMS AP: %.4f', ...
            i, T_trial, eo_area, eo_jerk, rms_ml, rms_ap));
        xlabel('ML Acceleration (m/s^2)'); 
        if i == 1, ylabel('AP Acceleration (m/s^2)'); end
    end
    
    sgtitle(sprintf('AP-ML 95%% Confidence Ellipses & Metrics: Participant %s', participantName), ...
        'FontSize', 14, 'FontWeight', 'bold');
end

%% Print Mean ± SD Summary Table for Part 1 Report
for p = 1:length(allData)
    fprintf('\n=== Summary for Participant %s (JERK normalized to %.0fs) ===\n', allData(p).ParticipantID, T_ref);
    conds = {'EO_Data', 'EC_Data'};
    labels = {'Eyes Open (EO)', 'Eyes Closed (EC)'};

    for c = 1:2
        trials = allData(p).(conds{c});
        nT = length(trials);
        rms_ml = zeros(1, nT); rms_ap = zeros(1, nT);
        area95 = zeros(1, nT); jerk   = zeros(1, nT);

        for i = 1:nT
            d = trials{i};
            ml_c = d.acc_ml - mean(d.acc_ml);
            ap_c = d.acc_ap - mean(d.acc_ap);

            rms_ml(i) = sqrt(mean(ml_c.^2));
            rms_ap(i) = sqrt(mean(ap_c.^2));

            eigVal = eig(cov(ml_c, ap_c));
            area95(i) = pi * chi_val * sqrt(eigVal(1) * eigVal(2));

            d_ml = diff(d.acc_ml) / dt;
            d_ap = diff(d.acc_ap) / dt;
            T_trial = length(d_ml) * dt;
            jerk(i) = (0.5 * sum((d_ap.^2 + d_ml.^2) * dt)) * (T_ref / T_trial);
        end

        fprintf('%s:\n', labels{c});
        fprintf('  RMS ML:   %.4f ± %.4f m/s^2\n',   mean(rms_ml), std(rms_ml));
        fprintf('  RMS AP:   %.4f ± %.4f m/s^2\n',   mean(rms_ap), std(rms_ap));
        fprintf('  95%% Area: %.4f ± %.4f m^2/s^4\n', mean(area95), std(area95));
        fprintf('  JERK:     %.2f ± %.2f m^2/s^5\n',   mean(jerk),   std(jerk));
    end
end

% clear all; clc; close all;

BELL_TEST_folder = '.\BELL_TEST';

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

opts = detectImportOptions('participants.csv');
  opts.DataLines = [2, inf];
  participantsData = readtable('participants.csv', opts);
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

% pairs    = nchoosek(1:4, 2);
% pairName = CONDITIONS(pairs(:, 1))' + " vs " + CONDITIONS(pairs(:, 2))';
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
function S = readScores(f)
% bell_Scores.csv: ';' separator, BOM, "Nan" text, empty trailing rows/columns
    opts = detectImportOptions(f, 'Delimiter', ';', 'Encoding', 'UTF-8');
    vars = {'Trial', 'N_Bells_40s', 'N_Errors_40s'};
    opts = setvartype(opts, vars, 'double');
    opts = setvaropts(opts, vars, 'TreatAsMissing', {'Nan', 'NaN', 'nan', ''});
    S = readtable(f, opts);
    S = S(~isnan(S.Trial), vars);
end

% function A = rmAnova(X)
% % One-way repeated-measures ANOVA (X: n subjects x k conditions).
% % p-values from the F distribution via betainc (no toolbox needed).
%     [n, k] = size(X);
%     gm   = mean(X(:));
%     ssC  = n * sum((mean(X, 1) - gm) .^ 2);           % between conditions
%     ssS  = k * sum((mean(X, 2) - gm) .^ 2);           % between subjects
%     ssE  = sum((X(:) - gm) .^ 2) - ssC - ssS;         % error (condition x subject)
%     df1  = k - 1;  df2 = (k - 1) * (n - 1);
%     if ssE <= 0, F = 0; else, F = (ssC / df1) / (ssE / df2); end
%     fP   = @(F, d1, d2) betainc(d2 / (d2 + d1 * F), d2 / 2, d1 / 2);   % upper tail of F
% 
%     % Greenhouse-Geisser epsilon (sphericity correction)
%     C = cov(X);  m = mean(C(:));  rm = mean(C, 2);
%     den = (k - 1) * (sum(C(:) .^ 2) - 2 * k * sum(rm .^ 2) + k ^ 2 * m ^ 2);
%     if den > 0, eps = k ^ 2 * (trace(C) / k - m) ^ 2 / den; else, eps = 1; end
%     eps = min(max(eps, 1 / (k - 1)), 1);
% 
%     A = struct('F', F, 'df1', df1, 'df2', df2, 'p', fP(F, df1, df2), ...
%                'eps', eps, 'pGG', fP(F, df1 * eps, df2 * eps), 'eta2p', ssC / (ssC + ssE));
% end
% 
% function [p, t] = pairedT(a, b)
% % Two-sided paired t-test; p-value from the t distribution via betainc.
%     d = a(:) - b(:);
%     n = numel(d);
%     sd = std(d);
%     if sd == 0
%         if mean(d) == 0, t = 0; p = 1; else, t = Inf; p = 0; end
%         return
%     end
%     t  = mean(d) / (sd / sqrt(n));
%     df = n - 1;
%     p  = betainc(df / (df + t ^ 2), df / 2, 0.5);
% end
% 
% function pAdj = holmCorrection(p)
% % Holm-Bonferroni correction
%     [ps, idx] = sort(p(:));
%     m = numel(ps);
%     pAdj = zeros(m, 1);
%     pAdj(idx) = min(1, cummax((m:-1:1)' .* ps));
% end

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

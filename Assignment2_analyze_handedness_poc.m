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
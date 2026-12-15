%% Proof of Concept: Video-Touchscreen Synchronization & Handedness Analysis
clear; clc; close all;

% =========================================================================
% 1. CONFIGURATION: Your 3 proof-of-concept trials
% =========================================================================
participantsFile = 'participants.csv';
screenW = 1920;      % Touchscreen width (px)
screenH = 1080;      % Touchscreen height (px)
screenMidX = 960.0;  % Horizontal midline (px)

% Set manualFrame = NaN to auto-detect the 1st touch peak,
% OR enter the exact video frame number of the 1st touch (e.g., 95).
trials(1) = struct('ID', 'S18', 'poseFile', './MOCAP_DATA/S18_13/pose_keypoints_S18_13_filtered.csv', ...
                   'touchFile', './BELL_TEST/S18/S18_13_touches.csv', 'manualFrame', NaN);
trials(2) = struct('ID', 'S17', 'poseFile', './MOCAP_DATA/S17_01/pose_keypoints_S17_01_filtered.csv', ...
                   'touchFile', './BELL_TEST/S17/S17_01_touches.csv', 'manualFrame', NaN);
trials(3) = struct('ID', 'S16', 'poseFile', './MOCAP_DATA/S16_13/pose_keypoints_S16_13_filtered.csv', ...
                   'touchFile', './BELL_TEST/S16/S16_13_touches.csv', 'manualFrame', NaN);

% Load participants.csv
partTable = readtable(participantsFile, 'Delimiter', ';');

% Table to collect all touches across trials
allTouches = table();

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
    tTouch1 = tTouch(1);

    % --- B. Clean wrist trajectories (keep participant on right side & good confidence) ---
    validSubj = (pose.nose_x > 1350) & (pose.nose_confidence > 0.35);

    okL = validSubj & (pose.left_wrist_confidence > 0.35);
    okR = validSubj & (pose.right_wrist_confidence > 0.35);

    lwX = NaN(height(pose), 1); lwY = NaN(height(pose), 1);
    rwX = NaN(height(pose), 1); rwY = NaN(height(pose), 1);
    lwX(okL) = pose.left_wrist_x(okL);  lwY(okL) = pose.left_wrist_y(okL);
    rwX(okR) = pose.right_wrist_x(okR); rwY(okR) = pose.right_wrist_y(okR);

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

    nT = height(touches);
    handUsed = strings(nT, 1);
    for i = 1:nT
        if isnan(lwAtTouch(i)) || isnan(rwAtTouch(i))
            handUsed(i) = "Unknown";
        elseif lwAtTouch(i) > rwAtTouch(i)
            handUsed(i) = "Left Hand";
        else
            handUsed(i) = "Right Hand";
        end
    end

    isLeftScreen = touches.x_px < screenMidX;
    L_LH = sum(isLeftScreen & handUsed == "Left Hand");
    L_RH = sum(isLeftScreen & handUsed == "Right Hand");
    L_tot = sum(isLeftScreen);

    R_LH = sum(~isLeftScreen & handUsed == "Left Hand");
    R_RH = sum(~isLeftScreen & handUsed == "Right Hand");
    R_tot = sum(~isLeftScreen);

    % --- F. Lookup participant Group & Handedness ---
    pIdx    = find(strcmp(string(partTable.Participant_ID), pid), 1);
    gtGroup = string(partTable.Group(pIdx));
    gtHand  = string(partTable.Handedness(pIdx));
    lqRaw   = partTable.LateralityQuotient(pIdx);
    if isnumeric(lqRaw)
        gtLQ = lqRaw;
    else
        gtLQ = str2double(strrep(string(lqRaw), ',', '.'));
    end

    fprintf('\n====================================================================\n');
    fprintf('Participant %s (Group %s) | Ground Truth: %s (LQ = %.1f)\n', pid, gtGroup, gtHand, gtLQ);
    fprintf('Sync: %s -> Offset = %+.3f s\n', syncLabel, offset);
    fprintf('--------------------------------------------------------------------\n');
    fprintf('Left Side  (n=%2d): Left Hand = %5.1f%% (%d) | Right Hand = %5.1f%% (%d)\n', ...
            L_tot, 100*L_LH/max(L_tot,1), L_LH, 100*L_RH/max(L_tot,1), L_RH);
    fprintf('Right Side (n=%2d): Left Hand = %5.1f%% (%d) | Right Hand = %5.1f%% (%d)\n', ...
            R_tot, 100*R_LH/max(R_tot,1), R_LH, 100*R_RH/max(R_tot,1), R_RH);

    % Store touch coordinates and labels for the screen maps
    trialTbl = table(repmat(string(pid), nT, 1), repmat(gtGroup, nT, 1), ...
                     repmat(gtHand, nT, 1), touches.x_px, touches.y_px, handUsed, ...
                     'VariableNames', {'ID', 'Group', 'Handedness', 'X_px', 'Y_px', 'HandUsed'});
    allTouches = [allTouches; trialTbl]; %#ok<AGROW>

    % --- G. Diagnostic trajectory plot ---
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
    title(sprintf('%s (Group %s, %s) — Offset = %+.3f s', pid, gtGroup, gtHand, offset));
    legend('Location', 'best');
end

% =========================================================================
% 3. TOUCHSCREEN SPATIAL MAP BY PARTICIPANT (CONSTANT 16:9 SCREEN RATIO)
% =========================================================================
participantIDs = unique(allTouches.ID, 'stable');
nP = length(participantIDs);

% Colors: Blue = Left Hand, Red = Right Hand, Gray = Unknown
colLeft  = [0.20, 0.55, 1.00];
colRight = [0.95, 0.25, 0.25];
colUnk   = [0.60, 0.60, 0.60];

% Small jitter (+/- 6 px) so overlapping bell touches remain visible
rng(42);
xSwarm = allTouches.X_px + (rand(height(allTouches), 1) - 0.5) * 12;
ySwarm = allTouches.Y_px + (rand(height(allTouches), 1) - 0.5) * 12;

figure('Name', 'Touchscreen Hand-Use Map by Participant', 'Position', [50, 220, 1550, 380]);
tiledlayout(1, nP, 'TileSpacing', 'compact', 'Padding', 'compact');

for p = 1:nP
    nexttile;
    hold on; box on; grid on;

    pid = participantIDs(p);
    sub = (allTouches.ID == pid);

    isLH  = sub & (allTouches.HandUsed == "Left Hand");
    isRH  = sub & (allTouches.HandUsed == "Right Hand");
    isUnk = sub & (allTouches.HandUsed == "Unknown");

    plot(xSwarm(isLH),  ySwarm(isLH),  'x', 'Color', colLeft,  'MarkerSize', 8, 'LineWidth', 1.8);
    plot(xSwarm(isRH),  ySwarm(isRH),  'o', 'Color', colRight, 'MarkerSize', 7, 'LineWidth', 1.6);
    plot(xSwarm(isUnk), ySwarm(isUnk), '^', 'Color', colUnk,   'MarkerSize', 6, 'LineWidth', 1.2);

    xlim([0, screenW]);
    ylim([0, screenH]);
    set(gca, 'YDir', 'reverse');
    daspect([1 1 1]);

    xline(screenMidX, '--', 'Color', [0.6 0.6 0.6], 'LineWidth', 1.2, 'HandleVisibility', 'off');
    text(screenMidX * 0.5, 55, 'Left Screen',  'HorizontalAlignment', 'center', 'Color', [0.65 0.65 0.65], 'FontSize', 9);
    text(screenMidX * 1.5, 55, 'Right Screen', 'HorizontalAlignment', 'center', 'Color', [0.65 0.65 0.65], 'FontSize', 9);

    pGrp  = allTouches.Group(find(sub, 1));
    pHand = allTouches.Handedness(find(sub, 1));
    title(sprintf('%s (Group %s, %s) — n = %d', pid, pGrp, pHand, sum(sub)));
    xlabel('Screen X (px)');
    if p == 1, ylabel('Screen Y (px)'); end
end

hDummyL = plot(NaN, NaN, 'x', 'Color', colLeft,  'MarkerSize', 8, 'LineWidth', 1.8, 'DisplayName', 'Left Hand');
hDummyR = plot(NaN, NaN, 'o', 'Color', colRight, 'MarkerSize', 7, 'LineWidth', 1.6, 'DisplayName', 'Right Hand');
hDummyU = plot(NaN, NaN, '^', 'Color', colUnk,   'MarkerSize', 6, 'LineWidth', 1.2, 'DisplayName', 'Unknown (tracking gap)');
lgd = legend([hDummyL, hDummyR, hDummyU], 'Orientation', 'horizontal');
lgd.Layout.Tile = 'north';

% =========================================================================
% 4. COMBINED TOUCHSCREEN MAP BY HANDEDNESS (ALL PARTICIPANTS MIXED)
% =========================================================================
handednessList = unique(allTouches.Handedness, 'stable');
nH = length(handednessList);

figure('Name', 'Combined Touchscreen Hand-Use Map by Handedness', 'Position', [120, 140, 680 * nH, 450]);
tiledlayout(1, nH, 'TileSpacing', 'compact', 'Padding', 'compact');

for h = 1:nH
    nexttile;
    hold on; box on; grid on;

    hLabel = handednessList(h);
    sub    = (allTouches.Handedness == hLabel);

    isLH  = sub & (allTouches.HandUsed == "Left Hand");
    isRH  = sub & (allTouches.HandUsed == "Right Hand");
    isUnk = sub & (allTouches.HandUsed == "Unknown");

    plot(xSwarm(isLH),  ySwarm(isLH),  'x', 'Color', colLeft,  'MarkerSize', 8, 'LineWidth', 1.8);
    plot(xSwarm(isRH),  ySwarm(isRH),  'o', 'Color', colRight, 'MarkerSize', 7, 'LineWidth', 1.6);
    plot(xSwarm(isUnk), ySwarm(isUnk), '^', 'Color', colUnk,   'MarkerSize', 6, 'LineWidth', 1.2);

    % Constant 16:9 screen aspect ratio
    xlim([0, screenW]);
    ylim([0, screenH]);
    set(gca, 'YDir', 'reverse');
    daspect([1 1 1]);

    xline(screenMidX, '--', 'Color', [0.6 0.6 0.6], 'LineWidth', 1.2, 'HandleVisibility', 'off');
    text(screenMidX * 0.5, 55, 'Left Screen',  'HorizontalAlignment', 'center', 'Color', [0.65 0.65 0.65], 'FontSize', 10);
    text(screenMidX * 1.5, 55, 'Right Screen', 'HorizontalAlignment', 'center', 'Color', [0.65 0.65 0.65], 'FontSize', 10);

    includedIDs = strjoin(unique(allTouches.ID(sub), 'stable'), ', ');
    title(sprintf('%s (%s) — n = %d touches', hLabel, includedIDs, sum(sub)));
    xlabel('Screen X (px)');
    if h == 1, ylabel('Screen Y (px)'); end
end

hDummyL2 = plot(NaN, NaN, 'x', 'Color', colLeft,  'MarkerSize', 8, 'LineWidth', 1.8, 'DisplayName', 'Left Hand');
hDummyR2 = plot(NaN, NaN, 'o', 'Color', colRight, 'MarkerSize', 7, 'LineWidth', 1.6, 'DisplayName', 'Right Hand');
hDummyU2 = plot(NaN, NaN, '^', 'Color', colUnk,   'MarkerSize', 6, 'LineWidth', 1.2, 'DisplayName', 'Unknown (tracking gap)');
lgd2 = legend([hDummyL2, hDummyR2, hDummyU2], 'Orientation', 'horizontal');
lgd2.Layout.Tile = 'north';
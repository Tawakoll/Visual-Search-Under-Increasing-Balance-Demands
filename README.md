# Visual Search Under Increasing Balance Demands: A Comparative Dual-Task Study

## Code Organization

All MATLAB scripts are located inside the `matlab code/` folder:

- **`matlab code/code after integration/`** — Final scripts after integration (run with the repository root as the current working directory):
  - `Part1_balance_data.m`: Standalone script for **Part 1 – Static Postural Assessment (EO vs EC)** using the team balance dataset (`./Team9`).
  - `code.m`: Integrated script for **Part 2 – Cognitive-Motor Dual-Task Analysis**, combining the analyses for **RQ1, RQ2, RQ3, and RQ4** (`./BELL_TEST` and `participants.csv`).
- **`matlab code/code before integration/`** — Original individual scripts prior to integration (`Part1_balance_data.m`, `RQ1_RQ2.m`, `RQ3.m`, `RQ4.m`).

---

## Research Questions (Part 2 – Cognitive-Motor Dual-Task Analysis)

**Objective:** Investigate cognitive learning, previous training, and the effects of postural conditions on cognitive performance and trunk movement across all experimental groups:
- **Group A (18 trials):** Cognitive learning in stable standing (`ST`), followed by common wobble board (`WB`) assessments and four randomized dual-task conditions (`ST`, `AP`, `ML`, `FO`).
- **Group B (18 trials):** Cognitive learning on the wobble board (`WB`), with stable-standing pre/post-tests (`ST`), followed by common `WB` assessments and four randomized dual-task conditions.
- **Group C (6 trials):** No preliminary cognitive learning; starts directly with the first common `WB` assessment, four randomized dual-task conditions, and final common `WB` assessment.

### RQ1 – Cognitive Acquisition
> **How does concurrent postural demand affect the acquisition of a novel cognitive task?**

Investigate changes in cognitive performance across the learning trials of Groups A and B:
- Plot cognitive performance as a function of trial number.
- Compare the evolution of performance between the two learning conditions.
- Compare cognitive performance in the stable-standing pre-test (Trial 1) and post-test (Trial 12) for Groups A and B, before and after their respective training phases.

### RQ2 – Prior Learning and Learning Context
> **How do prior cognitive learning and the context in which the task is learned affect subsequent dual-task performance?**

Compare the performance of Groups A, B, and C during the first common dual-task trial on the wobble board:
- Visualize and compare the cognitive performance across the three groups and interpret potential differences in relation to prior training and learning context.

### RQ3 – Postural Difficulty
> **How do different postural conditions affect cognitive task performance?**

Investigate cognitive performance across the four randomized postural conditions (`ST`, `AP`, `ML`, `FO`):
- Compare the number or percentage of correctly identified bells across conditions, visualize, and interpret differences between postural conditions.

### RQ4 – Postural Control During Dual-Task Performance
> **How does postural control during a cognitive-motor dual task vary across different postural conditions?**

Analyze trunk IMU recordings collected during the Bell Test and select at least one motor parameter to characterize trunk movement:
- Compare the selected parameter across different postural conditions, visualize, and interpret the results.

---

## Part 1 – Static Postural Assessment (EO vs EC)

**Objective:** Quantify trunk motion during quiet standing with Eyes Open (`EO`) and Eyes Closed (`EC`) using the trunk IMU recordings acquired by the team (`./Team9`), visualizing AP and ML acceleration time series, computing AP/ML Root Mean Square (`RMS`), plotting the 95% confidence ellipse and its area, calculating trunk `JERK`, and summarizing `Mean ± SD` across repetitions.

### Part 1 MATLAB Code (`matlab code/code after integration/Part1_balance_data.m`)

```matlab
%% Load data from each participant
clear all; clc; close all;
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
```

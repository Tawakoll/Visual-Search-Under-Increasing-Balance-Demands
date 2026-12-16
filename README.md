# Visual Search Under Increasing Balance Demands: A Comparative Dual-Task Study

## Code location

All MATLAB scripts are in `matlab code/`:

- `matlab code/code after integration/` holds the final scripts: `Part1_balance_data.m` for the Part 1 quiet-standing balance analysis (`./Team9`), `code.m` for the integrated Part 2 dual-task analysis covering RQ1 through RQ4 (`./BELL_TEST` and `participants.csv`), and `Assignment2_analyze_handedness.m` for the Assignment 2 analysis (`./MOCAP_DATA`) .
- `matlab code/code before integration/` keeps the separate scripts from before the merge (`Part1_balance_data.m`, `RQ1_RQ2.m`, `RQ3.m`, and `RQ4.m`).

## Research questions (Part 2: Cognitive-motor dual-task analysis)

Part 2 investigates cognitive learning, prior training context, and the effect of postural challenge on visual search (35 target bells in 40 s) and trunk motion across three participant groups. Group A completed 18 trials: a stable-standing (`ST`) pre-test on Trial 1, `ST` cognitive practice across Trials 2 to 11, an `ST` post-test on Trial 12, a first common wobble board (`WB`) trial on Trial 13, four randomized dual-task conditions (`ST`, `AP`, `ML`, `FO`) across Trials 14 to 17, and a final common `WB` trial on Trial 18. Group B also completed 18 trials on the same schedule, except Trials 2 to 11 took place on the wobble board (`WB`) between the `ST` pre-test and `ST` post-test. Group C completed 6 trials with no preliminary practice, starting directly at the first common `WB` trial, then the four randomized dual-task conditions, and ending with the final `WB` trial.

### RQ1: Cognitive acquisition

How does concurrent postural demand affect the acquisition of a novel cognitive task?

Tracks cognitive performance across the learning trials of Groups A and B by plotting bell scores as a function of trial number. The analysis compares score progression between stable standing and wobble board practice, along with the stable-standing pre-test (Trial 1) and post-test (Trial 12) before and after each group's training phase.

### RQ2: Prior learning and learning context

How do prior cognitive learning and the context in which the task is learned affect subsequent dual-task performance?

Compares Groups A, B, and C during the first common dual-task assessment on the wobble board (Trial 13 for Groups A and B; Trial 1 for Group C). Plotting cognitive scores across all three groups shows how prior task familiarity and training surface carry over to an unstable platform.

### RQ3: Postural difficulty

How do different postural conditions affect cognitive task performance?

Examines cognitive scores across the four randomized dual-task conditions (`ST`, `AP`, `ML`, `FO`). Both the raw count and the percentage of bells found in 40 s are plotted across conditions to measure how balance difficulty affects visual search.

### RQ4: Postural control during dual-task performance

How does postural control during a cognitive-motor dual task vary across different postural conditions?

Uses trunk IMU signals recorded during the Bell Test to characterize trunk sway across postural conditions. The script extracts `RMS_AP`, `RMS_ML`, 95% confidence ellipse area, and `JERK`, then plots and compares each parameter across `ST`, `AP`, `ML`, and `FO`.

## Part 1: Static postural assessment (EO vs EC)

Quantifies trunk motion during quiet standing with Eyes Open (`EO`) and Eyes Closed (`EC`) from the team's trunk IMU recordings in `./Team9` (`matlab code/code after integration/Part1_balance_data.m`).


## Assignment 2 : Handedness

Detect which side of the screen has been touched by which hand using markerless MOCAP data. 
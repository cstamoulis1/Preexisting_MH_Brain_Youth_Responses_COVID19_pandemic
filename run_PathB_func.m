% ======================================================================================
% PATH B MODELING JOB SUBMISSION SCRIPT
%
% This script defines key parameters for the Path B statistical modeling 
% pipeline and submits batch jobs for execution.
%
% First, define the input parameters and submit the jobs.
% Once the jobs are complete, execute the 2nd block to combine the files 
% for individual surveys into a single file. Finally, execute the last 
% block to create spreadsheets of the results with find_significance_PathB.m

% ======================================================================================
% DEFINE INPUT PARAMETERS

% Path to the folder where the necessary data files are stored (string)
% Example: '/n/data1/bch/radiology/stamoulis/COOPERATION_STUDY/NEW_RAs/MATTHEW/modeling/covid_code/data'
path_to_data = fullfile('/n/data1/bch/radiology/stamoulis/COOPERATION_STUDY/NEW_RAs/MATTHEW/modeling/covid_code/data');

% Filenames for the main data tables containing any independent variables (string)
% e.g., subject demographics, CBCL survey data, scan parameters...
% This should be a .mat file containing a table called 'scan_table_A', which 
% should include a column of subject IDs named 'src_subject_id'
% File must be found in path_to_data
% Example: 'scan_table_A.mat'
cohortA_filename = 'scan_table_A.mat';
cohortB_filename = 'scan_table_B.mat';

% Filenames for the arrays of subject IDs for each survey (string)
% This should be a .mat file containing a 1x7 cell array called 'sub_lists_A', 
% where each cell includes a list of subject IDs
% File must be found in path_to_data
% Example: 'covid_sub_lists_cohortA.mat'
sublistA_filename = 'covid_sub_lists_cohortA.mat';
sublistB_filename = 'covid_sub_lists_cohortB.mat';

% Base control variables (cell array of strings - included in every model)
base_controls = {'propensity', 'age', 'sex', 'race_ethnicity_twoCat', ...
                 'familyincome', 'bmi_zscore_sex', 'pds_score', ...
                 'percent_censored', 'scan_hour'};

% Independent variables of interest (cell array of strings - independent variables)
% These are the primary predictors in the analysis. Users can modify these to 
% any variable contained within cohort[A/B]_filename.mat.
% Each variable will be analyzed independetly from the others in the array.
% vars_of_interest = {'cbcl_depression_t', 'cbcl_anxiety_t', ...
%                     'cbcl_attention_t', 'cbcl_aggressive_t', ...
%                     'cbcl_internal_t', 'cbcl_external_t', ...
%                     'cbcl_prefers_alone', 'cbcl_withdrawn'};
vars_of_interest = {'cbcl_depression_t'};


% Additional modeling parameters
run_name                   = 'best';                % 'best' or '2ndbest'
thresholding_method        = 'moderate_outlier';    % 'median', 'percentile75', 'moderate_outlier', or 'extreme'
  num_cores                  = 4;                     % Number of cores to submit jobs with parallelization (necessary for node-level analyses)
lme                        = true;                  % Use linear mixed-effects models (LME)
mixed_effect_var           = 'site';                % Variable for which random effects are included
logistic                   = false;                 % Use logistic regression? (False = linear regression)
adjustments                = {};                    % Variables to include as additional covariates in all models
interaction_vars           = {};                    % Interaction variables to include in all models (see README)
combine_pds_score          = true;                  % Combine PDS score categories? (False = separate)
before_covid_only          = false;                 % Restrict analysis to pre-pandemic data only if one dataset is analyzed and includes brains scanned before and during the pandemic
do_interaction = false; % Flag for whether to include interaction terms with vars_of_interest 

% Full path (including file name) of file for saving model statistics
% DO NOT INCLUDE THE .MAT EXTENSION IN THIS STRING
outputfile_mat = fullfile(pwd, 'results', 'mat', 'func_association_models_pathB');

% Full path (including file name) of file for saving a spreadsheet of results
% DO NOT INCLUDE THE .XLSX EXTENSION IN THIS STRING
outputfile_xlsx = fullfile(pwd, 'results', 'xlsx', 'func_association_results_pathB');

% =========================================================================

% Append run name to 'percent_censored' control variable 
idx = find(strcmp(base_controls, 'percent_censored'));
base_controls{idx} = [base_controls{idx} '_' run_name];

% Load tables of ROI groups and brain props
roi_groups = matfile(fullfile(path_to_data, 'ROIGroups_01-Aug-2024.mat')).ROIGroups;
resp_table_connectome = load(fullfile(path_to_data, 'connectome_props_Y2.mat')).connectome_props.(run_name).(thresholding_method);
resp_table_network = load(fullfile(path_to_data, 'network_props_Y2.mat')).network_props.(run_name).(thresholding_method);
resp_table_node = load(fullfile(path_to_data, 'node_props_Y2.mat')).node_props.(run_name).(thresholding_method);

% Load in main data tables for each cohort
scan_table_A = load(fullfile(path_to_data, cohortA_filename)).scan_table_A;
scan_table_B = load(fullfile(path_to_data, cohortB_filename)).scan_table_B;

% Load in lists of subject IDs
sub_lists_cohortA = load(fullfile(path_to_data, sublistA_filename)).sub_lists_A;
sub_lists_cohortB = load(fullfile(path_to_data, sublistB_filename)).sub_lists_B;

% Submit jobs to run models
c=parcluster;
c.AdditionalProperties.MemPerCPU='3000';
c.AdditionalProperties.QueueName='short';
c.AdditionalProperties.WallTime='08:00:00';

% Cohort A
for cv_idx = 1:7 % Data from 7 surveys collected during the pandemic were analyzed
    pred_table = scan_table_A(ismember(scan_table_A.src_subject_id, sub_lists_cohortA{cv_idx}), :);
    
    ja_con{cv_idx} = c.batch(@modeling_PathB_func_connectome, 0, {path_to_data, base_controls, pred_table, resp_table_connectome, [outputfile_mat '_connectome_cohortA_cv' num2str(cv_idx) '.mat'], [outputfile_xlsx '_connectome_cohortA.xlsx'], 'Cohort A', vars_of_interest, adjustments, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score});
    ja_net{cv_idx} = c.batch(@modeling_PathB_func_network, 0, {path_to_data, base_controls, pred_table, resp_table_network, [outputfile_mat '_network_cohortA_cv' num2str(cv_idx) '.mat'], [outputfile_xlsx '_network_cohortA.xlsx'], 'Cohort A', vars_of_interest, adjustments, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score});
    ja_nod{cv_idx} = c.batch(@modeling_PathB_func_node, 0, {path_to_data, base_controls, pred_table, resp_table_node, roi_groups, [outputfile_mat '_node_cohortA_cv' num2str(cv_idx) '.mat'], [outputfile_xlsx '_node_cohortA.xlsx'], 'Cohort A', vars_of_interest, adjustments, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score}, 'Pool', num_cores);
end

% Cohort B
for cv_idx = 1:7 % Data from 7 surveys collectedduring the pandemic were analyzed
    pred_table = scan_table_B(ismember(scan_table_B.src_subject_id, sub_lists_cohortB{cv_idx}), :);
    
    % Jobs associated with analyses of the entire connectome
    jb_con{cv_idx} = c.batch(@modeling_PathB_func_connectome, 0, {path_to_data, base_controls, pred_table, resp_table_connectome, [outputfile_mat '_connectome_cohortB_cv' num2str(cv_idx) '.mat'], [outputfile_xlsx '_connectome_cohortB.xlsx'], 'Cohort B', vars_of_interest, adjustments, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score});

    % Jobs associated with analyses of individual networks
    jb_net{cv_idx} = c.batch(@modeling_PathB_func_network, 0, {path_to_data, base_controls, pred_table, resp_table_network, [outputfile_mat '_network_cohortB_cv' num2str(cv_idx) '.mat'], [outputfile_xlsx '_network_cohortB.xlsx'], 'Cohort B', vars_of_interest, adjustments, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score});

    % Jobs associated with analysis of individual regions (network nodes)
    jb_nod{cv_idx} = c.batch(@modeling_PathB_func_node, 0, {path_to_data, base_controls, pred_table, resp_table_node, roi_groups, [outputfile_mat '_node_cohortB_cv' num2str(cv_idx) '.mat'], [outputfile_xlsx '_node_cohortB.xlsx'], 'Cohort B', vars_of_interest, adjustments, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score}, 'Pool', num_cores);
end

clearvars -except ja_con ja_net ja_nod jb_con jb_net jb_nod

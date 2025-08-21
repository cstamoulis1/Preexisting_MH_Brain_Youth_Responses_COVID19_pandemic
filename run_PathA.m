% ======================================================================================
% PATH A MODELING JOB SUBMISSION SCRIPT
%
% This script defines key parameters for the Path A statistical modeling 
% pipeline and submits two batch jobs for execution.
% The manuscript analyzed two cohorts and the code is set up for this analysis. 
% Users may remove lines related to the second cohort if analyzing only one cohort.
%
% First, define the input parameters and submit the jobs.
% Once the jobs are complete, execute the last block of this script to 
% create spreadsheets of the results with find_significance_PathA.m

% ======================================================================================
% DEFINE INPUT PARAMETERS

% Path to the folder where the necessary data files are stored (string)
% Example: '/n/data1/bch/radiology/stamoulis/COOPERATION_STUDY/NEW_RAs/MATTHEW/modeling/covid_code/data'
path_to_data = fullfile('/n/data1/bch/radiology/stamoulis/COOPERATION_STUDY/NEW_RAs/MATTHEW/modeling/covid_code/data');

% Filenames for the main data tables containing any independent variables (string)
% e.g., subject demographics, CBCL survey data, scan parameters...
% This should be a .mat file containing a table called 'scan_table_A', which 
% should include a column of subject IDs named 'src_subject_id'
% Example: 'scan_table_A.mat'
cohortA_filename = 'scan_table_A.mat';
cohortB_filename = 'scan_table_B.mat';

% Base control variables (cell array of strings - included in every model)
% In this manuscript these include demographics and other participant characteristics
base_controls = {'propensity', 'age', 'sex', 'race_ethnicity_twoCat', ...
                 'familyincome', 'bmi_zscore_sex', 'pds_score'};

% Survey-specific adjustments to be included in models
pandemic_controls = {'scan_to_cv', 'pandemic_to_cv', 'parental_engagement_cv_z'};

% Independent variables of interest (cell array of strings - independent variables)
% These are the primary predictors in the analysis. Users can modify these to 
% any variable contained within cohort[A/B]_filename.mat.
% Each variable will be analyzed independetly from the others in the array.
vars_of_interest = {'cbcl_depression_t', 'cbcl_anxiety_t', ...
                    'cbcl_attention_t', 'cbcl_aggressive_t', ...
                    'cbcl_internal_t', 'cbcl_external_t', ...
                    'cbcl_prefers_alone', 'cbcl_withdrawn'};

% Dependent variables of interest  (cell array of strings - dependent variables)
% These are the primary response variables in the analysis. Users can modify
% these to any survey-specific variables contained within cohort[A/B]_filename.mat.
resp_vars = {'mental_health', 'positive_affect', 'negative_affect', ...
             'felt_sad', 'pstr_stress', 'stressful_y', 'felt_alone', ...
             'felt_lonely', 'felt_angry', 'felt_scared', 'something_awful'};

% Additional modeling parameters
lme                        = true;                  % Use linear mixed-effects models (LME)
mixed_effect_var           = 'site';                % Variable for which random effects are included
logistic                   = false;                 % Use logistic regression? (False = linear regression)
combine_pds_score          = true;                  % Combine PDS score categories? (False = separate)
before_covid_only          = false;                 % Restrict analysis to pre-pandemic data only if dataset includes participants measured before and during the pandemic
include_prior_outcomes     = false;                 % Include all outcomes from surveys prior to the one being evaluated as covariates
average_prior_outcomes     = true;                 % Include an average of the outcomes from prior surveys as covariates
include_recent_prior       = false;                 % Include the outcome from the most recent prior survey as a covariate
do_interaction             = false;                  % Flag for including an interaction term in the analysis 

% Variables to create multiplicative interaction terms with vars_of_interest
% Include '_cv' in the variable name if it is survey-specific
%interaction_vars = {'parental_engagement_cv_z'}; %this parameter is multiplied by the primary predictor of interest    
interaction_vars = []; %no interaction term

% Full path (including file name) of file for saving model statistics
% DO NOT INCLUDE THE .MAT EXTENSION IN THIS STRING
outputfile_mat = fullfile(pwd, 'results', 'mat', 'results_models_pathA_nointeract');

% Full path (including file name) of file for saving a spreadsheet of results
% DO NOT INCLUDE THE .XLSX EXTENSION IN THIS STRING
outputfile_xlsx = fullfile(pwd, 'results', 'xlsx', 'results_models_pathA_nointeract');

% ======================================================================================
% PREPARE DATA

% Load in main data tables for each cohort
scan_table_A = load(fullfile(path_to_data, cohortA_filename)).scan_table_A;
scan_table_B = load(fullfile(path_to_data, cohortB_filename)).scan_table_B;

% Add variations of COVID response variables (e.g., mental_health_cv1, ...cv2, ...cv3) 
all_resp_vars = {};
for resp_idx = 1:numel(resp_vars)
    col_names = scan_table_A.Properties.VariableNames;
    for i = 1:numel(col_names)
        if contains(col_names{i}, resp_vars{resp_idx}) && (contains(col_names{i}, '_z') || contains(col_names{i}, '_t'))
            all_resp_vars = [all_resp_vars col_names{i}];
        end
    end
end
resp_vars = all_resp_vars;

% Append survey-specific adjustments to base_controls
for i = 1:numel(pandemic_controls)
    for j = 1:7
        control_var = pandemic_controls{i};
        if contains(control_var, '_z')
            base_controls = [base_controls [strrep(control_var, '_z', '') num2str(j) '_z']];
        else
            base_controls = [base_controls [control_var num2str(j)]];
        end
    end
end

% ======================================================================================
% INITIALIZE PARALLEL COMPUTING CLUSTER

c = parcluster;                                  % Initialize parcluster object
c.AdditionalProperties.MemPerCPU = '3000';       % Allocate 3GB RAM per CPU
c.AdditionalProperties.WallTime  = '02:00:00';   % Set job time limit (8 hours)
c.AdditionalProperties.QueueName = 'short';      % Assign job to priority queue

% ======================================================================================
% SUBMIT MODELING JOB

% Job submission to Harvard's Parallel Computing Cluster using Slurm Workload Manager
j = {};
j{end+1} = c.batch(@modeling_PathA, 0, {base_controls, scan_table_A, [outputfile_mat '_cohortA.mat'], [outputfile_xlsx '_cohortA.xlsx'], vars_of_interest, resp_vars, before_covid_only, lme, mixed_effect_var, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior, do_interaction, interaction_vars});
j{end+1} = c.batch(@modeling_PathA, 0, {base_controls, scan_table_B, [outputfile_mat '_cohortB.mat'], [outputfile_xlsx '_cohortB.xlsx'], vars_of_interest, resp_vars, before_covid_only, lme, mixed_effect_var, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior, do_interaction, interaction_vars});

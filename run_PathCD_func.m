% ======================================================================================
% PATH C/D MODELING JOB SUBMISSION SCRIPT
%
% This script defines key parameters for the Path C/D statistical modeling 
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

% Survey-specific mhvars to be included in models
pandemic_controls = {'scan_to_cv', 'pandemic_to_cv', 'parental_engagement_cv_z'};

% Dependent variables of interest  (cell array of strings - dependent variables)
% These are the primary response variables in the analysis. Users can modify
% these to any survey-specific variables contained within cohort[A/B]_filename.mat.
base_resp_vars = {'mental_health', 'positive_affect', 'negative_affect', ...
                  'felt_sad', 'pstr_stress', 'stressful_y', 'felt_alone', ...
                  'felt_lonely', 'felt_angry', 'felt_scared', 'something_awful'};

% Variables to include as additional covariates in all models, one at a time.
% Our Path D analysis included 8 pre-pandemic mental health measures as additional 
% parameters in the models. This should be empty to replicate Path C.
mhvars = {'cbcl_depression_t', 'cbcl_anxiety_t', ...
          'cbcl_attention_t', 'cbcl_aggressive_t', ...
          'cbcl_internal_t', 'cbcl_external_t', ...
          'cbcl_prefers_alone', 'cbcl_withdrawn'};

% Simplified names of the above are used for  output files and sheets in the Excel file.
% This should be empty to replicate Path C of the mediation model (brain->covid survey outcomes)
% This needs to match the original mhvars list selected
mhvars_cleaned = {'depression', 'anxiety', ...
                  'attention', 'aggressive', ...
                  'internal', 'external', ...
                  'preferalone', 'withdrawn'};

% Additional modeling parameters
run_name                   = 'best';                % 'best' or '2ndbest'
thresholding_method        = 'moderate_outlier';    % 'median', 'percentile75', 'moderate_outlier', or 'extreme'
num_cores                  = 4;                     % Number of cores to submit parallelized jobs with 
lme                        = true;                  % Use linear mixed-effects models (LME)
mixed_effect_var           = 'site';                % Variable for which random effects are included
logistic                   = false;                 % Use logistic regression? (False = linear regression)
interaction_vars           = {};                    % Interaction variables to include in all models (see README)
combine_pds_score          = true;                  % Combine PDS score categories? (False = separate)
before_covid_only          = false;                 % Restrict analysis to pre-pandemic data only
include_prior_outcomes     = false;                 % Include all outcomes from prior surveys as covariates
average_prior_outcomes     = false;                 % Include an average of the outcomes from prior surveys as covariates
include_recent_prior       = false;                 % Include the outcome from the most recent prior survey as a covariate
brain_mh_interactions      = false;                 % Include interaction terms only when the model is tested as an interaction model
do_interaction             = false;                 % Flag for whether to include interaction terms with vars_of_interest

% Full path (including file name) of file for saving model statistics
% DO NOT INCLUDE THE .MAT EXTENSION IN THIS STRING
%Example:
outputfile_mat = fullfile(pwd, 'cs_results', 'mat', 'func_survey_results');

% Full path (including file name) of file for saving a spreadsheet of results
% DO NOT INCLUDE THE .XLSX EXTENSION IN THIS STRING
%Example:
outputfile_xlsx = fullfile(pwd, 'cs_results', 'xlsx', 'func_survey_results');

% =========================================================================

% Append run name to 'percent_censored' control variable 
idx = find(strcmp(base_controls, 'percent_censored'));
base_controls{idx} = ['percent_censored_' run_name];

% Load in main data tables for each cohort
scan_table_A = load(fullfile(path_to_data, cohortA_filename)).scan_table_A;
scan_table_B = load(fullfile(path_to_data, cohortB_filename)).scan_table_B;

% Add variations of COVID response variables (e.g., mental_health_cv1, ...cv2, ...cv3)new_resp_vars = {};
new_resp_vars = {};
for resp_idx = 1:numel(base_resp_vars)
    col_names = scan_table_A.Properties.VariableNames;
    for i = 1:numel(col_names)
        if contains(col_names{i}, base_resp_vars{resp_idx}) && (contains(col_names{i}, '_z') || contains(col_names{i}, '_t'))
            new_resp_vars = [new_resp_vars col_names{i}];
        end
    end
end
base_resp_vars = new_resp_vars;

% Append survey-specific mhvars to base_controls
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

% Load tables of ROI groups and brain props
roi_groups = matfile(fullfile(path_to_data, 'ROIGroups_01-Aug-2024.mat')).ROIGroups;
prop_table_connectome = load(fullfile(path_to_data, 'connectome_props_Y2.mat')).connectome_props.(run_name).(thresholding_method);
prop_table_network = load(fullfile(path_to_data, 'network_props_Y2.mat')).network_props.(run_name).(thresholding_method);
prop_table_node = load(fullfile(path_to_data, 'node_props_Y2.mat')).node_props.(run_name).(thresholding_method);

% Instantiate parallel cluster
c=parcluster;
c.AdditionalProperties.MemPerCPU='3000';
c.AdditionalProperties.QueueName='short';
c.AdditionalProperties.WallTime='08:00:00';

% Load in lists of subject IDs
sub_lists_A = load(fullfile(path_to_data, sublistA_filename)).sub_lists_A;
sub_lists_B = load(fullfile(path_to_data, sublistB_filename)).sub_lists_B;

% SUBMIT MODELING JOBS
if isempty(mhvars)
% Cohort A - PATH C (brain-> covid survey outcomes)
    for cv_idx = 1:7
        pred_table = scan_table_A(ismember(scan_table_A.src_subject_id, sub_lists_A{cv_idx}), :);
        resp_vars = base_resp_vars(contains(base_resp_vars, ['cv'  num2str(cv_idx)]));

        ja_con{cv_idx} = c.batch(@modeling_PathCD_func_connectome, 0, {base_controls, base_resp_vars, pred_table, prop_table_connectome, [outputfile_mat '_connectome_cohortA_cv' num2str(cv_idx) '.mat'], resp_vars, mhvars, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior}, 'Pool', num_cores);
        ja_net{cv_idx} = c.batch(@modeling_PathCD_func_network, 0, {base_controls, base_resp_vars, pred_table, prop_table_network, [outputfile_mat '_network_cohortA_cv' num2str(cv_idx) '.mat'], resp_vars, mhvars, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior}, 'Pool', num_cores);
        ja_nod{cv_idx} = c.batch(@modeling_PathCD_func_node, 0, {base_controls, base_resp_vars, pred_table, prop_table_node, roi_groups, [outputfile_mat '_node_cohortA_cv' num2str(cv_idx) '.mat'], resp_vars, mhvars, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior}, 'Pool', num_cores);
    
    end

    % Cohort B - PATH C (brain-> covid survey outcomes)
    for cv_idx = 1:7
        pred_table = scan_table_B(ismember(scan_table_B.src_subject_id, sub_lists_B{cv_idx}), :);
        resp_vars = base_resp_vars(contains(base_resp_vars, ['cv'  num2str(cv_idx)]));
        
        jb_con{cv_idx} = c.batch(@modeling_PathCD_func_connectome, 0, {base_controls, base_resp_vars, pred_table, prop_table_connectome, [outputfile_mat '_connectome_cohortB_cv' num2str(cv_idx) '.mat'], resp_vars, mhvars, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior}, 'Pool', num_cores);
        jb_net{cv_idx} = c.batch(@modeling_PathCD_func_network, 0, {base_controls, base_resp_vars, pred_table, prop_table_network, [outputfile_mat '_network_cohortB_cv' num2str(cv_idx) '.mat'], resp_vars, mhvars, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior}, 'Pool', num_cores);
        jb_nod{cv_idx} = c.batch(@modeling_PathCD_func_node, 0, {base_controls, base_resp_vars, pred_table, prop_table_node, roi_groups, [outputfile_mat '_node_cohortB_cv' num2str(cv_idx) '.mat'], resp_vars, mhvars, before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior}, 'Pool', num_cores);
    end
else
    for i = 1:numel(mhvars)
	      % Cohort A - PATH D (mental health + brain -> covid survey outcomes)
        for cv_idx = 1:7
            pred_table = scan_table_A(ismember(scan_table_A.src_subject_id, sub_lists_A{cv_idx}), :);
            resp_vars = base_resp_vars(contains(base_resp_vars, ['cv'  num2str(cv_idx)]));
            
            ja_con{cv_idx} = c.batch(@modeling_PathCD_func_connectome, 0, {base_controls, base_resp_vars, pred_table, prop_table_connectome, [outputfile_mat '_connectome_cohortA_cv' num2str(cv_idx) '_' mhvars_cleaned{i} '.mat'], resp_vars, mhvars(i), before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior}, 'Pool', num_cores);
            ja_net{cv_idx} = c.batch(@modeling_PathCD_func_network, 0, {base_controls, base_resp_vars, pred_table, prop_table_network, [outputfile_mat '_network_cohortA_cv' num2str(cv_idx) '_' mhvars_cleaned{i} '.mat'], resp_vars, mhvars(i), before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior, brain_mh_interactions}, 'Pool', num_cores);
            ja_nod{cv_idx} = c.batch(@modeling_PathCD_func_node, 0, {base_controls, base_resp_vars, pred_table, prop_table_node, roi_groups, [outputfile_mat '_node_cohortA_cv' num2str(cv_idx) '_' mhvars_cleaned{i} '.mat'], resp_vars, mhvars(i), before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior}, 'Pool', num_cores);
        end
        
        % Cohort B - PATH D (mental health + brain -> covid survey outcomes)
        for cv_idx = 1:7
            pred_table = scan_table_B(ismember(scan_table_B.src_subject_id, sub_lists_B{cv_idx}), :);
            resp_vars = base_resp_vars(contains(base_resp_vars, ['cv'  num2str(cv_idx)]));
            
            jb_con{cv_idx} = c.batch(@modeling_PathCD_func_connectome, 0, {base_controls, base_resp_vars, pred_table, prop_table_connectome, [outputfile_mat '_connectome_cohortB_cv' num2str(cv_idx) '_' mhvars_cleaned{i} '.mat'], resp_vars, mhvars(i), before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior}, 'Pool', num_cores);
            jb_net{cv_idx} = c.batch(@modeling_PathCD_func_network, 0, {base_controls, base_resp_vars, pred_table, prop_table_network, [outputfile_mat '_network_cohortB_cv' num2str(cv_idx) '_' mhvars_cleaned{i} '.mat'], resp_vars, mhvars(i), before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior, brain_mh_interactions}, 'Pool', num_cores);
            jb_nod{cv_idx} = c.batch(@modeling_PathCD_func_node, 0, {base_controls, base_resp_vars, pred_table, prop_table_node, roi_groups, [outputfile_mat '_node_cohortB_cv' num2str(cv_idx) '_' mhvars_cleaned{i} '.mat'], resp_vars, mhvars(i), before_covid_only, lme, mixed_effect_var, do_interaction, interaction_vars, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, include_recent_prior}, 'Pool', num_cores);
        end
    end
end

% Wait for jobs to finish
for j = 1:length(ja_con)
    wait(ja_con{j});
end
for j = 1:length(ja_net)
    wait(ja_net{j});
end
for j = 1:length(ja_nod)
    wait(ja_nods{j});
end
for j = 1:length(jb_con)
    wait(jb_con{j});
end
for j = 1:length(jb_net)
    wait(jb_net{j});
end
for j = 1:length(jb_nod)
    wait(jb_nods{j});
end

% Create Excel sheets containing statistics of significant associations
c.AdditionalProperties.MemPerCPU='6000';
j = c.batch(@create_spreadsheets_PathCD_func, 0, {path_to_data, outputfile_mat, outputfile_xlsx, lme, mhvars, mhvars_cleaned, brain_mh_interactions});

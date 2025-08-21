======================================================================
run_PathA.m
======================================================================
SETUP INSTRUCTIONS:

This script defines and submits modeling jobs for Path A of the COVID
modeling pipeline, analyzing associations between pre-pandemic mental
health variables and COVID-survey outcomes across two cohorts. It also 
generates spreadsheets of significant results after model execution.

To run the full Path A pipeline:
1. Ensure all required data files are present in the specified path_to_data directory.
2. Modify modeling parameters (predictors, responses, controls, etc.) as needed.
3. Run this script locally or submit it on a Slurm-based compute cluster (e.g., Harvard's O2).
4. After jobs complete, run the second block of code at the bottom of the script, or manually
   call find_significance_PathA to extract and save significant associations.

======================================================================
PARALLEL CLUSTER REQUIREMENTS:

1. Memory Allocation:
   - Allocate at least 3 GB of memory per CPU.

2. Walltime:
   - Default walltime is 2 hours.
   - Adjust this higher if analyzing more vars_of_interest or resp_vars.

3. Queue:
   - Submits to the short queue by default.

======================================================================
PARAMETERS (DEFINED IN SCRIPT)

path_to_data (string)
   * Folder containing input .mat files (e.g., scan_table_A.mat, scan_table_B.mat)
   * Example: '/n/data1/.../covid_code/data'

cohortA_filename, cohortB_filename (string)
   * Filenames of .mat tables containing variables for each cohort
   * Each file must contain a table named scan_table_A or scan_table_B
   * Each table must include the column src_subject_id

base_controls (cell array of strings)
   * Covariates included in all models
   * Example: {'age', 'sex', 'race_ethnicity_twoCat', ...}

pandemic_controls (cell array of strings)
   * Additional timepoint-specific controls (e.g., scan_to_cv)
   * Variables should be labeled ending in the survey number,
   * e.g., scan_to_cv1, scan_to_cv2, scan_to_cv3, etc.
   * In this cell array, include the base variable name without
   * the number, e.g., 'scan_to_cv', and the code will automatically
   * include the relevant variable for each survey's models.

vars_of_interest (cell array of strings)
   * Predictors (independent variables) of interest
   * Example: {'cbcl_depression_t', 'cbcl_anxiety_t', ...}

resp_vars (cell array of strings)
   * Base names for COVID-survey response variables
   * Expanded to include variations like mental_health_cv1, mental_health_cv2_z, etc.

interaction_vars (cell array of strings)
   * Variables to interact with predictors (e.g., moderator variables)
   * Example: {'parental_engagement_cv_z'}
   * If this is a timepoint-specific variable, the variables for each survey should
   * be labeled with '..._cv1...', '..._cv2...'. etc. The string provided to this
   * cell array should include the whole label EXCEPT the survey number.

lme (logical)
   * Whether to use linear mixed-effects models
   * true recommended to model site-level variation

mixed_effect_var (string)
   * Variable to group random effects
   * Example: 'site'

logistic (logical)
   * Use logistic regression instead of linear regression
   * Example: false

combine_pds_score (logical)
   * If true, converts pubertal stage 5 values to 4

before_covid_only (logical)
   * If true, limits the dataset to scanned before the pandemic

include_prior_outcomes / average_prior_outcomes / include_recent_prior (logical)
   * Specify whether to adjust for prior outcome values
   * Only one should typically be set to true per run

outputfile_mat (string)
   * Base path to save .mat results (cohort suffixes will be added)

outputfile_xlsx (string)
   * Base path to save .xlsx spreadsheets of significant results

======================================================================
OUTPUT:

* .mat files for each cohort:
   - Contains model coefficients and statistics
   - Example: var_association_models_pathA_cohortA.mat

* .xlsx files for each cohort:
   - Contains tables of statistically significant associations
   - Example: var_association_results_pathA_cohortA.xlsx





======================================================================
run_PathB_func.m and run_PathB_struc.m
======================================================================
SETUP INSTRUCTIONS:

These scripts define and submit modeling jobs for Path B of the COVID 
modeling pipeline. They analyze associations between pre-pandemic mental 
health variables and brain measures collected across two cohorts.

- run_modeling_PathB_func.m is for functional MRI outcomes 
  (connectome-, network-, and node-level topology).
- run_modeling_PathB_struc.m is for structural MRI outcomes 
  (i.e., volume, thickness, white matter intensity).

To run the full Path B pipeline:
1. Ensure all required data files are present in the specified path_to_data directory.
2. Modify modeling parameters (predictors, responses, controls, etc.) as needed.
3. Run each script locally or submit them on a Slurm-based compute cluster (e.g., Harvard's O2).
4. After jobs complete, run the second block of code at the bottom of each script, or manually call 
   find_significance_PathB_func and find_significance_PathB_structo extract and save significant associations.

======================================================================
PARALLEL CLUSTER REQUIREMENTS:

Memory Allocation:
   - Allocate at least 3 GB of memory per CPU.

Walltime:
   - Default walltime is 8 hours.
   - Adjust this higher if analyzing more vars_of_interest or resp_vars.

Queue:
   - Submits to the short queue by default.

======================================================================
PARAMETERS (DEFINED IN SCRIPT)

path_to_data (string)
   * Folder containing input .mat files (e.g., scan_table_A.mat, scan_table_B.mat)
   * Example: '/n/data1/.../covid_code/data'

cohortA_filename, cohortB_filename (string)
   * Filenames of .mat tables containing variables for each cohort
   * Each file must contain a table named scan_table_A or scan_table_B
   * Each table must include the column src_subject_id

sublistA_filename, sublistB_filename (string)
   * Files containing sub_lists_A and sub_lists_B (1x7 cell arrays),
     with subject IDs per survey

base_controls (cell array of strings)
   * Covariates included in all models
   * Functional models should include 'percent_censored' and 'scan_hour'
   * Example: {'age', 'sex', 'race_ethnicity_twoCat', 'percent_censored', 'scan_hour', ...}

vars_of_interest (cell array of strings)
   * Predictors (independent variables) of interest
   * Example: {'cbcl_depression_t', 'cbcl_anxiety_t', ...}

adjustments (cell array of strings)
   * Additional covariates included in all models
   * Set to {} for none

interaction (cell array of 1x2 string cells)
   * Pairs of variables to include as interaction terms
   * Example: {{'cbcl_internal_t', 'familyincome'}}

lme (logical)
   * Whether to use linear mixed-effects models
   * true recommended to model site-level variation

mixed_effect_var (string)
   * Variable to group random effects
   * Example: 'site'

logistic (logical)
   * Use logistic regression instead of linear regression
   * Example: false

combine_pds_score (logical)
   * If true, converts pubertal stage 5 values to 4

before_covid_only (logical)
   * If true, limits the dataset to scanned before the pandemic

run_name (string, functional only)
   * 'best' or '2ndbest' to specify the preprocessing run

thresholding_method (string, functional only)
   * Options: 'median', 'percentile75', 'moderate_outlier', 'extreme'

num_cores (integer, functional only)
   * Number of cores for parallel node-level models
   * Example: 4

outputfile_mat (string)
   * Base path to save .mat results (survey- and cohort-specific suffixes will be added)

outputfile_xlsx (string)
   * Base path to save .xlsx spreadsheets of significant results

======================================================================
OUTPUT:

Functional analysis (run_modeling_PathB_func.m):
   * .mat files with modeling results for:
     - connectome-level properties
     - network-level properties
     - node-level properties
   * .xlsx spreadsheets for each domain, per cohort
     - Example: func_association_results_pathB_network_cohortA.xlsx

Structural analysis (run_modeling_PathB_struc.m):
   * .mat file with survey-level structural results per cohort
   * .xlsx spreadsheet per cohort
     - Example: struc_association_results_pathB.xlsx





======================================================================
run_PathCD_func.m and run_PathCD_struc.m
======================================================================
SETUP INSTRUCTIONS:

These scripts define and submit modeling jobs for Path C and Path D of the 
COVID modeling pipeline. The analysis tests associations between COVID-survey
mental health outcomes, brain features, and optionally pre-pandemic mental 
health as well. The key distinction:

- Path C excludes pre-pandemic mental health variables as covariates.
- Path D includes them one at a time to assess independent mediation.

To run the full Path C/D pipeline:
1. Ensure all required data files are present in the specified path_to_data directory.
2. Modify modeling parameters (predictors, responses, controls, etc.) as needed.
3. Run each script locally or submit them on a Slurm-based compute cluster (e.g., Harvard's O2).
4. After jobs complete, run the second block of code to combine the sub-cohort files across surveys.
5. Run the code at the bottom of each script, or (not recommended) manually call 
   find_significance_PathCD_func and find_significance_PathCD_struc (or for Path D: create_mediation_table) 
   to extract and save significant associations.

======================================================================
PARALLEL CLUSTER REQUIREMENTS:

Memory Allocation:
   - Allocate at least 3 GB of memory per CPU

Walltime:
   - Default walltime is 8 hours.
   - Adjust this higher if analyzing more vars_of_interest or resp_vars.

Queue:
   - Submits to the short queue by default

======================================================================
PARAMETERS (DEFINED IN SCRIPT)

path_to_data (string)
   * Folder containing input .mat files (e.g., scan_table_A.mat, scan_table_B.mat)
   * Example: '/n/data1/.../covid_code/data'

cohortA_filename, cohortB_filename (string)
   * Filenames of .mat tables containing variables for each cohort
   * Each file must contain a table named scan_table_A or scan_table_B
   * Each table must include the column src_subject_id

sublistA_filename, sublistB_filename (string)
   * Files containing sub_lists_A and sub_lists_B (1x7 cell arrays),
     with subject IDs per survey

base_controls (cell array of strings)
   * Core covariates in all models
   * Functional models should include 'percent_censored' and 'scan_hour'
   * Example: {'age', 'sex', 'race_ethnicity_twoCat', 'percent_censored', 'scan_hour', ...}

pandemic_controls (cell array of strings)
   * Additional timepoint-specific controls (e.g., scan_to_cv)
   * Variables should be labeled ending in the survey number,
   * e.g., scan_to_cv1, scan_to_cv2, scan_to_cv3, etc.
   * In this cell array, include the base variable name without
   * the number, e.g., 'scan_to_cv', and the code will automatically
   * include the relevant variable for each survey's models.

base_resp_vars (cell array of strings)
   * Base names for COVID-survey response variables
   * Expanded to include variations like mental_health_cv1, mental_health_cv2_z, etc.

adjustments (cell array of strings)
   * For Path D only: pre-pandemic mental health variables added one at a time as covariates
   * Example: {'cbcl_depression_t', 'cbcl_anxiety_t', ...}
   
adjustments_cleaned (cell array of strings)
   * Short labels for each variable in adjustments (used for output naming)

run_name (string, functional only)
   * 'best' or '2ndbest' to specify the preprocessing run

thresholding_method (string, functional only)
   * Options: 'median', 'percentile75', 'moderate_outlier', 'extreme'

num_cores (integer, functional only)
   * Number of cores for parallel node-level models
   * Example: 4

lme (logical)
   * Whether to use linear mixed-effects models
   * true recommended to model site-level variation

mixed_effect_var (string)
   * Variable to group random effects
   * Example: 'site'

logistic (logical)
   * Use logistic regression instead of linear regression
   * Example: false

interaction (cell array of 1x2 string cells)
   * Pairs of variables to include as interaction terms
   * Example: {{'cbcl_internal_t', 'familyincome'}}

combine_pds_score (logical)
   * If true, converts pubertal stage 5 values to 4

before_covid_only (logical)
   * If true, limits the dataset to scanned before the pandemic

include_prior_outcomes (logical)
   * Whether to include all outcomes from prior surveys as covariates

average_prior_outcomes (logical)
   * Whether to include an average of the outcomes from prior surveys as covariates

include_recent_prior (logical)
   * Whether to include the outcome from the most recent prior survey as a covariate

brain_mh_interactions (logical)
   * Whether to include interaction term between adjustment and brain property

outputfile_mat (string)
   * Base path to save .mat results (survey- and cohort-specific suffixes will be added)

outputfile_xlsx (string)
   * Base path to save .xlsx spreadsheets of significant results

======================================================================
OUTPUT:

Path C:
   * One .mat file per level (connectome, network, node, or struc) per cohort
   * One .xlsx spreadsheet per level and cohort with significant associations

Path D:
   * One .mat file per level, adjustment, and cohort
   * .xlsx spreadsheets for:
     - Mediation-style association tables
     - Significant nodal associations 





======================================================================
sobel_tests.m
======================================================================
DESCRIPTION:

This function performs mediation testing using Sobel tests across three 
modeling paths (A, B, D) for both cohorts. Specifically, it tests whether 
the effect of pre-pandemic mental health variables on COVID-era outcomes 
is mediated through brain properties.

The function loads model outputs from the three paths:
- Path A: Pre-pandemic mental health --> Covid survey outcomes
- Path B: Pre-pandemic mental health --> Brain properties
- Path D: Pre-pandemic mental health + Brain properties --> Covid survey outcomes

It computes Sobel statistics for each survey, dependent variable, network, 
and brain feature, and determines whether mediation is full, partial, or absent.

======================================================================
REQUIRED INPUTS:

pathA_models (string)
   * Base filename for Path A models (without cohort suffix)
   * Example: 'var_association_models_pathA_cohort'

pathB_models (string)
   * Base filename for Path B models (without cohort suffix)
   * Example: 'func_association_models_pathB_FINAL_network_cohort'

pathD_models (string)
   * Base filename for Path D models (without cohort suffix)
   * Example: 'func_survey_models_CENTERED_network_cohort'

num_method (integer)
   * Method for computing the Sobel numerator
     - 1 = a*B (product of coefficients)
     - 2 = T - T' (difference in X coefficients)
   * Method 2 was used in the main analysis

path_to_results (string)
   * Directory where the model files are stored
   * Example: '/n/data1/.../results'

adjustment_vars (cell array of strings)
   * Variable names for pre-pandemic mental health predictors
   * Example: {'cbcl_internal_t', 'cbcl_external_t', ...}

adjustment_var_labels (cell array of strings)
   * Simplified labels for corresponding adjustment variables
   * Used in filenames and spreadsheet sheet names
   * Example: {'internal', 'external', ...}

======================================================================
OUTPUTS:

This function produces:
1. One .mat file per adjustment variable and cohort:
   * Contains four structs:
     - t_struct: All Sobel t-values
     - t_struct_sig: Subset with significant mediation effects
     - t_struct_med: Mediation classification (1 = full, 0 = partial, NaN = none)
     - t_struct_diff: Ratio of T' to T for significant cases

2. One Excel spreadsheet per cohort:
   * Tabulated summary of all mediation results
   * Includes:
     - Survey index
     - IV, DV, network
     - Property names
     - T-values
     - Mediation classification ('Partial' or 'Full')

======================================================================
NOTES:

* The same independent variables (X) must appear in all input models.
* Dependent variables (Y) must align across models, including survey suffixes.
* Significant mediation is defined as:
   - All three involved coefficients are significant
   - Absolute Sobel t-value >= 1.96 (p < 0.05)
* Visual network results are excluded from output
* Each cohort is processed separately
* T-values and mediation type are exported as comma-separated strings

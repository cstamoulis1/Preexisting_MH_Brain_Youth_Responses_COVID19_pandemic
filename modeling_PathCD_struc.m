function modeling_PathCD_struc(path_to_data, base_controls, base_resp_vars, pred_table, outputfile, resp_vars, adjustments, before_covid_only, lme, mixed_effect_var, do_interaction, interaction, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, use_recent_prior, brain_mh_interactions)

% Description:
%   This function models the relationship between a set of predictors and various structural 
%   brain properties, optionally filtering subjects scanned after COVID-19, adding interaction 
%   terms, and including mixed effects. It generates model statistics for each property and saves them 
%   in a structured output file.
%
% Input Arguments:
%   base_controls     - Cell array of strings specifying base control variables.
%   pred_table        - Table containing predictor data with subject IDs and related variables.
%   struc_data        - Structure containing brain properties data.
%   outputfile        - String specifying the name of the output file (without extension).
%   pred_of_interest  - Cell array of strings specifying predictor(s) of interest.
%   adjustments       - Cell array of strings specifying additional covariates.
%   before_covid_only - Logical flag to filter data to subjects scanned before COVID onset (3/11/20).
%   lme               - Logical flag to specify whether to include a mixed-effects model.
%   mixed_effect_var  - String specifying the variable for random effects if lme is true.
%   interaction       - Interaction cell array consisting of two variable names.
%
% Process:
%   1. Optionally filters subjects to only those scanned before COVID onset.
%   2. If specified, adds interaction terms between two variables.
%   3. Initializes structural brain property data from struc_data.
%   4. Defines cortical and subcortical region names.
%   5. Combines puberty stage 4 and 5 into a single group.
%   6. Constructs model data by combining predictor and region data.
%   7. For each predictor and region, fits a linear or mixed-effects model:
%      - Calculates model statistics (e.g., regression coefficients, confidence intervals).
%      - Extracts p-values for FDR correction.
%   8. Applies FDR correction to p-values.
%   9. Saves the model statistics in a structured output file.
%
% Structural Brain Properties Modeled:
%   - Cortical Thickness (thick)
%   - Volume (vol)
%   - White Matter (wm)
%
% Dependencies:
%   Path to 'get_mdl_stats' function for extracting model statistics.
%
% Notes:
%   - If lme is true, the mixed effect variable is included in the model as a random effect.
%   - Saves the results to a directory called 'results/mat' in the current working directory.

addpath('/n/data1/bch/radiology/stamoulis/COOPERATION_STUDY/NEW_RAs/MATTHEW/modeling/covid_code')

% Combine puberty stage 4 and 5 into one group (4)
if combine_pds_score
    pred_table.pds_score(pred_table.pds_score == 5) = 4;
end

% Filter down to only subjects scanned before COVID onset (3/11/20), if applicable
if before_covid_only
    pred_table = pred_table(pred_table.after_pandemic == 0, :);
end

% Remove all interactions if do_interactions is false
if ~do_interaction
    interaction = {};
end

% Add interaction terms to main table
if ~isempty(interaction)
    interaction_name = [interaction{1} '_x_' interaction{2}];
    adjustments = [adjustments interaction_name];
    pred_table.(interaction_name) = pred_table.(interaction{1}) .* pred_table.(interaction{2});
end

% Prepare structure of brain properties
struc_data = load(fullfile(path_to_data, 'ses_2Year_brain_struct_11-Apr-2023.mat'));
prop_struc = struct;
prop_struc.thick = struc_data.fsurf_cort.thick;
prop_struc.vol = [struc_data.fsurf_cort.vol struc_data.fsurf_subcort.vol];
prop_struc.vol.Properties.VariableNames{'3rdventricle'} = 'thirdventricle';
prop_struc.vol.Properties.VariableNames{'4thventricle'} = 'fourthventricle';
prop_struc.wm = struc_data.fsurf_cort.white_matter;

% Get property names and region names
cort_regions = prop_struc.thick.Properties.VariableNames;
all_regions = prop_struc.vol.Properties.VariableNames;

% List of statistics to return
stat_lst = {'regression_coef', 'beta_CI_low', 'beta_CI_up',...
            'std_beta', 'std_beta_CI_low', 'std_beta_CI_up',...
            'SE', 'Wald', 'pvalue','Intercept_pvalue','model_pvalue'};
adj_stat_lst = {'regression_coef', 'beta_CI_low', 'beta_CI_up',...
                'std_beta', 'std_beta_CI_low', 'std_beta_CI_up',...
                'pvalue', 'model_pvalue'};

% Preallocate cell arrays for results
prop_stats_cells = cell(numel(resp_vars), 1);
all_stats_cells = cell(numel(resp_vars), 1);

% Iterate over each response variable
for resp_idx = 1:numel(resp_vars)

    % Create name variables for the current outcome
    resp_var = resp_vars{resp_idx};
    covid_survey = regexp(resp_var, 'cv\d+', 'match', 'once');
    covid_survey_full = ['survey_' num2str(sscanf(covid_survey, 'cv%f'))];
    pred_table_cv = pred_table;

    % Remove irrelevant control varaiables (e.g., days_before_cv{2-6} for cv1)
    if ~isempty(covid_survey)
        controls = base_controls(~(contains(base_controls, '_cv') & ~contains(base_controls, covid_survey)));
    else
        controls = base_controls(~contains(base_controls, '_cv'));
    end

    % Add adjustments to controls
    controls = [controls adjustments];

    % Add outcomes from prior surveys to the controls array
    if include_prior_outcomes
        % Extract the base name, number, and optional suffix using regular expressions
        tokens = regexp(resp_var, '^(.*_cv)(\d+)(_standard)?$', 'tokens');
        if ~isempty(tokens)
            base_name = tokens{1}{1};   % e.g., 'mental_health_cv'
            num_value = str2double(tokens{1}{2}); % Extracted number (e.g., 3)
            suffix = tokens{1}{3};      % '_standard' or empty if not present
        end
        
        % Find all matching variables with numbers before num_value and same suffix
        prior_outcomes = {};
        for i = 1:numel(base_resp_vars)
            match_tokens = regexp(base_resp_vars{i}, '^(.*_cv)(\d+)(_standard)?$', 'tokens');
            if ~isempty(match_tokens)
                match_base = match_tokens{1}{1};
                match_num = str2double(match_tokens{1}{2});
                match_suffix = match_tokens{1}{3}; 
                
                % Match only those with the same base and suffix, but a smaller survey number
                if strcmp(match_base, base_name) && match_num < num_value && strcmp(match_suffix, suffix)
                    prior_outcomes{end+1} = base_resp_vars{i};
                end
            end
        end

        % Only include the most recent prior outcome as an adjustment
        if use_recent_prior && ~isempty(prior_outcomes)
            prior_outcomes = prior_outcomes{end};

        % Compute the median across all specified columns (ignoring NaNs)
        elseif average_prior_outcomes && ~isempty(prior_outcomes)
            pred_table_cv.(strrep([base_name suffix], '_cv', '_avg')) = median(table2array(pred_table_cv(:, prior_outcomes)), 2, 'omitnan');
            prior_outcomes = {strrep([base_name suffix], '_cv', '_avg')};
        end
        
        controls = [controls prior_outcomes];
    end

    % Initialize temporary structures for this resp_var
    prop_stats_temp = struct;
    all_stats_temp = struct;
    prop_vars = fieldnames(prop_struc)';

    % Iterate over each region
    for reg_idx = 1:numel(all_regions)
    
        region_name = all_regions{reg_idx};

        % Initialize statistics table
        if ismember(region_name, cort_regions)
            stat_tbl = array2table(NaN(numel(prop_vars), length(stat_lst)), 'VariableNames', stat_lst, 'RowNames', prop_vars);
        else
            stat_tbl = array2table(NaN(1, length(stat_lst)), 'VariableNames', stat_lst, 'RowNames', prop_vars(2));
        end

        if lme
            stat_tbl.lme_intercept_sig = repmat("", height(stat_tbl), 1);
            stat_tbl.lme_intercept_CI = repmat("", height(stat_tbl), 1);
            stat_tbl.lme_slope_sig = repmat("", height(stat_tbl), 1);
            stat_tbl.lme_slope_CI = repmat("", height(stat_tbl), 1);
        end

        % Initialize list of p-values for FDR correction
        if brain_mh_interactions
            p_values = NaN(height(stat_tbl), 2 + numel(controls));  % +2 for predictor of interest and interaction
        else
            p_values = NaN(height(stat_tbl), 1 + numel(controls));  % +1 for predictor of interest
        end
        
        % Iterate over each property
        for prop_idx = 1:height(stat_tbl)

            prop_name = stat_tbl.Properties.RowNames{prop_idx};
    
            disp(['Region: ' all_regions{reg_idx} ' (' num2str(reg_idx) '/' num2str(numel(all_regions)) ')    Predictor: ' prop_name '    Response: ' resp_var]);
            warning('OK');

            % Combine the predictor data and props data for creating the complete model table
            prop_table = prop_struc.(prop_name);
            prop_table.src_subject_id = prop_table.Properties.RowNames;
            model_data = innerjoin(pred_table_cv(:, ['src_subject_id', controls, resp_var, mixed_effect_var]), prop_table(:, {'src_subject_id', region_name}), 'Keys', 'src_subject_id');
            model_data.src_subject_id = [];

            % Optionally add interactions between the pre-pandemic mental
            % health term and brain parameter
            if brain_mh_interactions
                for adj_idx = 1:numel(adjustments)
                    adjustment = adjustments{adj_idx};
                    % model_data.([adjustment '_x_' region_name '_' prop_name]) = (model_data.(adjustment) - mean(model_data.(adjustment), 'omitmissing')) .* (model_data.(region_name) - mean(model_data.(region_name), 'omitmissing'));
                    model_data.([adjustment '_x_' region_name '_' prop_name]) = model_data.(adjustment) .* model_data.(region_name);
                    prop_controls = [controls(1:end-1) [adjustment '_x_' region_name '_' prop_name] controls(end)];
                end
                model_data = model_data(:, [prop_controls resp_var mixed_effect_var region_name]);
            else
                prop_controls = controls;
            end

            % Construct the model formula
            mdl_spec = [resp_var, ' ~ ', strjoin(prop_controls, ' + ') ' + ' region_name];
            
            if lme
                % Add random effects for intercept and slope
                mdl_spec = [mdl_spec ' + (' region_name ' | ' mixed_effect_var ')'];
    
                % Check for NaN values in response
                valid_indices = ~isnan(model_data.(resp_var)) & ~isinf(model_data.(resp_var));
                model_data = model_data(valid_indices, :);

                % Fit the linear mixed effect model
                try
                    if logistic
                        mdl = fitglme(model_data, mdl_spec, 'Distribution', 'binomial', 'Link', 'logit');
                    else
                        mdl = fitlme(model_data, mdl_spec);
                    end
                catch me
                    warning(me.message)
                end
    
                % Get mixed effect statistics
                [~, ~, params] = covarianceParameters(mdl);
                intercept_lower = params{1}.Lower(1);
                intercept_upper = params{1}.Upper(1);
                intercept_CI = ['[' num2str(intercept_lower) ', ' num2str(intercept_upper) ']'];
                slope_lower = params{1}.Lower(3);
                slope_upper = params{1}.Upper(3);
                slope_CI = ['[' num2str(slope_lower) ', ' num2str(slope_upper) ']'];
    
                % Check significance of mixed effects
                intercept_significance = 'Significant';
                slope_significance = 'Significant';
                if ((intercept_lower <= 0) && (intercept_upper >= 0)) || isnan(intercept_lower) || isnan(intercept_upper)
                    intercept_significance = 'Not significant';
                end
                if (slope_lower <= 0) && (slope_upper >= 0) || isnan(slope_lower) || isnan(slope_upper)
                    slope_significance = 'Not significant';
                end
            else
                % Fit the linear model
                try
                    if logistic
                        mdl = fitglm(model_data, mdl_spec, 'Distribution', 'binomial', 'Link', 'logit');
                    else
                        mdl = fitglm(model_data, mdl_spec);
                    end
                catch me
                    warning(me.message)
                end
            end

            if strcmp(lastwarn, 'OK')
                % Initialize table to save adjustment statistics
                adj_stat_tbl = array2table(NaN(length(mdl.CoefficientNames)-2, length(adj_stat_lst)), 'VariableNames', adj_stat_lst, 'RowNames', mdl.CoefficientNames(2:end-1));
                stat_idx = find(strcmp(mdl.CoefficientNames, region_name));
                
                % Get statistics for predictor of interest and adjustments
                for coef = 2:length(mdl.CoefficientNames)   % Start at 2 to skip intercept
                    if coef == stat_idx
                        % Add model stats for current predictor to the main table
                        stat_row = get_mdl_stats(mdl, coef, stat_lst);
                        if lme
                            stat_row.lme_intercept_sig = intercept_significance;
                            stat_row.lme_intercept_CI = intercept_CI;
                            stat_row.lme_slope_sig = slope_significance;
                            stat_row.lme_slope_CI = slope_CI;
                        end
                        stat_tbl(prop_idx, :) = stat_row;
                        p_values(prop_idx, 1) = stat_row.pvalue;
                    else
                        % Add model stats for adjustment to the adjustments table
                        adj_stat_row = get_mdl_stats(mdl, coef, adj_stat_lst);
                        adj_stat_tbl(coef - 1, :) = adj_stat_row;
                        p_values(prop_idx, coef) = adj_stat_row.pvalue;
                    end
                end    
            else
                % Save error message to log file
                log_file = 'model_errors.log';  % Define the log file name
                error_message = lastwarn;       % Get the last warning message
                timestamp = datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss');  % Current timestamp
                log_entry = sprintf('[%s] Predictor: %s    Outcome: %s    Warning: %s\n', ...
                                     timestamp, resp_var, covid_survey_full, prop_vars{prop_idx}, error_message);
            
                % Append the error message to the log file
                fid = fopen(log_file, 'a');  % Open the file in append mode
                if fid ~= -1
                    fprintf(fid, log_entry);
                    fclose(fid);
                else
                    warning('Unable to open the log file for writing.');
                end

                % Mock table to store NaNs for this model
                adj_stat_tbl = array2table(NaN(length(mdl.CoefficientNames)-2, length(adj_stat_lst)), 'VariableNames', adj_stat_lst, 'RowNames', mdl.CoefficientNames(2:end-1));
            end

            % Save adjustments table
            % all_stats_reg{prop_idx} = adj_stat_tbl;
            % for row = 1:height(adj_stat_tbl)
            %     p_values(prop_idx, row + 1) = adj_stat_tbl.pvalue(row);
            % end
            % all_stats.(resp_var).(covid_survey_full).(region_name).(prop_name) = adj_stat_tbl;
            all_stats_temp.(resp_var).(region_name).(prop_name) = adj_stat_tbl;
    
        end
        
        % Add table to the main output structure
        % prop_stats.(resp_var).(covid_survey_full).(region_name) = stat_tbl;

        % Add a column of FDR corrected values
        for var_idx = 1:width(p_values)
            q_values = mafdr(p_values(:, var_idx), 'BHFDR', true);

            if var_idx == 1
                stat_tbl.qvalue = q_values;
                % prop_stats.(resp_var).(covid_survey_full).(region_name).qvalue = q_values;
            else
                for prop_idx = 1:height(stat_tbl)
                    % all_stats_reg{prop_idx}.qvalue(var-1) = q_values(prop_idx);
                    prop_name = stat_tbl.Properties.RowNames{prop_idx};
                    % all_stats.(resp_var).(covid_survey_full).(region_name).(prop_name).qvalue(var-1) = q_values(prop_idx);
                    all_stats_temp.(resp_var).(region_name).(prop_name).qvalue(var_idx-1) = q_values(prop_idx);
                end
            end
        end

        % Add table to the main output structure
        prop_stats_temp.(resp_var).(region_name) = stat_tbl;
    end

    % Store results for this resp_var
    prop_stats_cells{resp_idx} = prop_stats_temp;
    all_stats_cells{resp_idx} = all_stats_temp;
end

% After parfor, reassemble the structures
prop_stats = struct;
all_stats = struct;

for resp_idx = 1:numel(resp_vars)
    resp_var = resp_vars{resp_idx};

    % Move cell contents to final structure
    prop_stats.(resp_var) = prop_stats_cells{resp_idx}.(resp_var);
    all_stats.(resp_var) = all_stats_cells{resp_idx}.(resp_var);
end

% Combine structures into a single output structure
models = struct;
models.prop_stats = prop_stats;
models.all_stats = all_stats;

% Save file
output_dir = fileparts(outputfile);
if ~exist(output_dir, 'dir')
    mkdir(output_dir);
end
save(outputfile, 'models');

end
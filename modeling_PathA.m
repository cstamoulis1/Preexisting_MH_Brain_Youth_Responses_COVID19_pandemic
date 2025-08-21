function modeling_PathA(base_controls, scan_table, outputfile_mat, outputfile_xlsx, vars_of_interest, resp_vars, before_covid_only, lme, mixed_effect_var, logistic, combine_pds_score, include_prior_outcomes, average_prior_outcomes, use_recent_prior, do_interaction, interaction_vars)

% Combine puberty stage 4 and 5 into one group (4) 
if combine_pds_score
    scan_table.pds_score(scan_table.pds_score == 5) = 4;
end

% Filter down to only subjects scanned before COVID onset (3/11/20), if applicable
if before_covid_only
    pred_table = pred_table(pred_table.after_pandemic == 0, :);
end

% Remove all interactions if do_interactions is false
if ~do_interaction
    interaction_vars = {};
end

% Extract predictor data from scan_table
pred_vars = [base_controls vars_of_interest];
if lme
    pred_vars = [pred_vars mixed_effect_var];
end
model_data_full = scan_table(:, ['src_subject_id' pred_vars resp_vars]);

% List of statistics to return
stat_lst = {'regression_coef', 'beta_CI_low', 'beta_CI_up',...
            'std_beta', 'std_beta_CI_low', 'std_beta_CI_up',...
            'SE', 'Wald', 'pvalue','Intercept_pvalue','model_pvalue'};
adj_stat_lst = {'regression_coef', 'beta_CI_low', 'beta_CI_up',...
                'std_beta', 'std_beta_CI_low', 'std_beta_CI_up',...
                'pvalue', 'model_pvalue'};

% Initialize structure to store results
main_stats = struct;

% Initialize structure to store covariate statistics
all_stats = struct;

% Import lists of subjects used in each survey
sub_lists_A = load('/n/data1/bch/radiology/stamoulis/COOPERATION_STUDY/NEW_RAs/MATTHEW/modeling/covid_code/data/covid_sub_lists_cohortA.mat').sub_lists_A;
sub_lists_B = load('/n/data1/bch/radiology/stamoulis/COOPERATION_STUDY/NEW_RAs/MATTHEW/modeling/covid_code/data/covid_sub_lists_cohortB.mat').sub_lists_B;

% Iterate over each outcome
for resp_idx = 1:numel(resp_vars)

    resp_var = resp_vars{resp_idx};
    disp(resp_var)
    
    % Remove days_before_cv variables and subjects for other surveys
    covid_survey = regexp(resp_var, 'cv\d+', 'match', 'once');
    if ~isempty(covid_survey)
        controls = base_controls(~(contains(base_controls, '_cv') & ~contains(base_controls, covid_survey)));
        if contains(outputfile_mat, 'cohortA')
            covid_subs = sub_lists_A{str2double(regexp(covid_survey, '\d+', 'match'))};
        else
            covid_subs = sub_lists_B{str2double(regexp(covid_survey, '\d+', 'match'))};
        end
        model_data_cv = model_data_full(ismember(model_data_full.src_subject_id, covid_subs), 2:end);
    else
        controls = base_controls(~contains(base_controls, '_cv'));
        model_data_cv = model_data_full(:, 2:end);
    end

    % Add outcomes from prior surveys to the controls array
    if include_prior_outcomes
        % Extract the base name, number, and optional suffix using regular expressions
        tokens = regexp(resp_var, '^(.*_cv)(\d+)(_z)?$', 'tokens');
        if ~isempty(tokens)
            base_name = tokens{1}{1};   % e.g., 'mental_health_cv'
            num_value = str2double(tokens{1}{2}); % Extracted number (e.g., 3)
            suffix = tokens{1}{3};      % '_z' or empty if not present
        end
        
        % Find all matching variables with numbers before num_value and same suffix
        prior_outcomes = {};
        for i = 1:numel(resp_vars)
            match_tokens = regexp(resp_vars{i}, '^(.*_cv)(\d+)(_z)?$', 'tokens');
            if ~isempty(match_tokens)
                match_base = match_tokens{1}{1};
                match_num = str2double(match_tokens{1}{2});
                match_suffix = match_tokens{1}{3}; 
                
                % Match only those with the same base and suffix, but a smaller survey number
                if strcmp(match_base, base_name) && match_num < num_value && strcmp(match_suffix, suffix)
                    prior_outcomes{end+1} = resp_vars{i};
                end
            end
        end

        % Only include the most recent prior outcome as an adjustment
        if use_recent_prior && ~isempty(prior_outcomes)
            prior_outcomes = prior_outcomes{end};

        % Compute the median across all specified columns (ignoring NaNs)
        elseif average_prior_outcomes && ~isempty(prior_outcomes)
            model_data_cv.(strrep([base_name suffix], '_cv', '_avg')) = median(table2array(model_data_cv(:, prior_outcomes)), 2, 'omitnan');
            prior_outcomes = {strrep([base_name suffix], '_cv', '_avg')};
        end
        
        controls = [controls prior_outcomes];
    end

    if ~isempty(interaction_vars)
        p_values = NaN(numel(vars_of_interest), numel(interaction_vars) + numel(controls));
    else
        p_values = NaN(numel(vars_of_interest), 1 + numel(controls));
    end

    % Iterate over each predictor
    for var_idx = 1:numel(vars_of_interest)
    
        % Initialize statistics table
        stat_tbl = array2table(NaN(1, length(stat_lst)), 'VariableNames', stat_lst, 'RowNames', {resp_var});
       
        if lme
            stat_tbl.lme_intercept_sig = repmat("", height(stat_tbl), 1);
            stat_tbl.lme_intercept_CI = repmat("", height(stat_tbl), 1);
            stat_tbl.lme_slope_sig = repmat("", height(stat_tbl), 1);
            stat_tbl.lme_slope_CI = repmat("", height(stat_tbl), 1);
        end

        % If predictor is a control variable, remove it from controls
        if contains(vars_of_interest{var_idx}, controls)
            var_controls = controls(~contains(controls, vars_of_interest{var_idx}));
        else
            var_controls = controls;
        end

        if ~isempty(interaction_vars)
            for int_idx = 1:numel(interaction_vars)
                interaction = interaction_vars{int_idx};
                if contains(interaction, '_cv')
                    interaction = strrep(interaction, '_cv', ['_' covid_survey]);
                end
                model_data_cv.([vars_of_interest{var_idx} '_x_' interaction]) = model_data_cv.(vars_of_interest{var_idx}) .* model_data_cv.(interaction);
                var_controls = [var_controls(1:end-1) [vars_of_interest{var_idx} '_x_' interaction] var_controls(end)];
            end
        end

        model_data = model_data_cv(:, [var_controls vars_of_interest{var_idx} mixed_effect_var resp_var]);
        
        warning('OK');

        % Construct the model formula
        mdl_spec = [resp_var, ' ~ ', strjoin(var_controls, ' + ') ' + ' vars_of_interest{var_idx}];
    
        if lme
            % Add random effects for intercept and slope
            mdl_spec = [mdl_spec ' + (' vars_of_interest{var_idx} ' | ' mixed_effect_var ')'];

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
            adj_stat_tbl = array2table(NaN(length(mdl.CoefficientNames)-2, length(adj_stat_lst)), 'VariableNames', adj_stat_lst, 'RowNames', var_controls);
            
            stat_idx = find(strcmp(mdl.CoefficientNames, vars_of_interest{var_idx}));
    
            % Get statistics for predictor of interest and adjustments
            for coef = 2:length(mdl.CoefficientNames)   % Start at 2 to skip intercept
                if coef == stat_idx
                    % Add model stats for current predictor to the main table
                    stat_tbl = get_mdl_stats(mdl, coef, stat_lst);
                    if lme
                        stat_tbl.lme_intercept_sig = intercept_significance;
                        stat_tbl.lme_intercept_CI = intercept_CI;
                        stat_tbl.lme_slope_sig = slope_significance;
                        stat_tbl.lme_slope_CI = slope_CI;
                    end
                    p_values(var_idx, 1) = stat_tbl.pvalue;
                else
                    % Add model stats for adjustment to the adjustments table
                    adj_stat_row = get_mdl_stats(mdl, coef, adj_stat_lst);
                    adj_stat_tbl(coef - 1, :) = adj_stat_row;
                    p_values(var_idx, coef) = adj_stat_row.pvalue;
                end
            end    
        else
            % Save error message to log file
            log_file = 'model_errors.log';  % Define the log file name
            error_message = lastwarn;       % Get the last warning message
            timestamp = datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss');  % Current timestamp
            log_entry = sprintf('[%s] Predictor: %s    Outcome: %s    Warning: %s\n', ...
                                 timestamp, vars_of_interest{var_idx}, error_message);
            disp(error_message)
        
            % Append the error message to the log file
            fid = fopen(log_file, 'a');  % Open the file in append mode
            if fid ~= -1
                fprintf(fid, log_entry);
                fclose(fid);
            else
                warning('Unable to open the log file for writing.');
            end
    
            % Mock table to store NaNs for this model
            adj_stat_tbl = array2table(NaN(length(var_controls), length(adj_stat_lst)), 'VariableNames', adj_stat_lst, 'RowNames', var_controls);
        end
    
        % Add table to the main output structure
        all_stats.(resp_var).(vars_of_interest{var_idx}) = adj_stat_tbl;
    
        % Add table to the main output structure
        main_stats.(resp_var).(vars_of_interest{var_idx}) = stat_tbl;
    
    end

    % Add a column of FDR corrected values
    for var = 1:width(p_values)
        q_values = mafdr(p_values(:, var), 'BHFDR', true);
        
        for var_idx = 1:numel(vars_of_interest)
            if ~isnan(q_values(var_idx))
                if var == 1
                    main_stats.(resp_var).(vars_of_interest{var_idx}).qvalue = q_values(var_idx);
                else
                    all_stats.(resp_var).(vars_of_interest{var_idx}).qvalue(var-1) = q_values(var_idx);
                end
            end
        end
    end
end

% Combine structures into a single output structure
models = struct;
models.main_stats = main_stats;
models.all_stats = all_stats;

% Save file
output_dir = fileparts(outputfile_mat);
if ~exist(output_dir, 'dir')
    mkdir(output_dir);
end
save(outputfile_mat, 'models');

find_significance_PathA(outputfile_mat, outputfile_xlsx, lme);

end
function find_significance_PathCD_func(path_to_data, inputfile, outputfile, level_of_analysis, lme, tabname, pathD)

% Load model data
models = struct;
if pathD
    if contains(inputfile, 'cohortA')
        for cv_idx = 1:7
            cv_models = load(strrep(inputfile, 'cohortA', ['cohortA_cv' num2str(cv_idx)])).models;
            models.prop_stats.(['survey_' num2str(cv_idx)]) = cv_models.prop_stats;
            models.all_stats.(['survey_' num2str(cv_idx)]) = cv_models.all_stats;
        end
    else
        for cv_idx = 1:7
            cv_models = load(strrep(inputfile, 'cohortB', ['cohortB_cv' num2str(cv_idx)])).models;
            models.prop_stats.(['survey_' num2str(cv_idx)]) = cv_models.prop_stats;
            models.all_stats.(['survey_' num2str(cv_idx)]) = cv_models.all_stats;
        end
    end
else
    % Merge 7 sub-cohorts into one structure
    for cv_idx = 1:7
        cv_models = load(strrep(inputfile, '.mat', ['_cv' num2str(cv_idx) '.mat'])).models;
        models.prop_stats.(['survey_' num2str(cv_idx)]) = cv_models.prop_stats;
        models.all_stats.(['survey_' num2str(cv_idx)]) = cv_models.all_stats;
    end
end
    
roi_groups = load(fullfile(path_to_data, 'ROIGroups_01-Aug-2024.mat')).ROIGroups;
prop_stats = models.prop_stats;
all_stats = models.all_stats;

% Row names for Excel output
colNames = {'Outcome', 'Survey', 'Predictor', 'Node', 'Network', 'β (std)', ...
            'β CI (std)', 'β p-value (raw)', 'β p-value (adj)', ...
            'Model p-value', 'Intercept p-value',  'β (raw)', 'β CI (raw)'};

varTypes = {'string', 'string', 'string', 'string', 'string', 'double', 'double', ...
            'double', 'double', 'double', 'string', 'double', 'string'};

% Get the field names (response variables) of the struct
survey_vars = fieldnames(prop_stats);
pred_vars = fieldnames(prop_stats.(survey_vars{1}));
switch level_of_analysis
    case 'node'
        prop_names = fieldnames(prop_stats.(survey_vars{1}).(pred_vars{1}));
        node_names = prop_stats.(survey_vars{1}).(pred_vars{1}).(prop_names{1}).Properties.RowNames;
        % interaction_idx = find(contains(covariates_of_interest, '_x_'));
    case 'network'
        network_names = fieldnames(prop_stats.(survey_vars{1}).(pred_vars{1}));
        prop_names = prop_stats.(survey_vars{1}).(pred_vars{1}).(network_names{1}).Properties.RowNames;
        % interaction_idx = find(contains(covariates_of_interest, '_x_'));
        colNames(4) = [];
        varTypes(4) = [];
    case 'connectome'
        prop_names = prop_stats.(survey_vars{1}).(pred_vars{1}).Properties.RowNames;
        % interaction_idx = find(contains(covariates_of_interest, '_x_'));
        colNames(4:5) = [];
        varTypes(4:5) = [];
end

significant_result_count = 0;

% % Add column names for interaction stats, if applicable
% do_interaction = ~isempty(interaction_idx);
% if do_interaction
%     colNames = [colNames {'Interaction Term', 'Interaction β (std)', 'Interaction β CI (std)', ...
%                           'Interaction p-value (adj)'}];
%     varTypes = [varTypes {'string', 'string', 'string', 'string'}];
%     tabname = [tabname ' X'];
% end

% Add column names for covariates
colNames = [colNames {'Significant Covariates', 'Covariate p-values', ...
                      'Covariate βs (std)', 'Covariate β CIs (std)'}];
varTypes = [varTypes {'string', 'string', 'string', 'string'}];

% Add column names for mixed effect stats, if applicable
if lme
    colNames = [colNames {'Mixed Effect Intercept', 'Mixed Effect Intercept CI', ...
                          'Mixed Effect Slope', 'Mixed Effect Slope CI'}];
    varTypes = [varTypes {'string', 'string', 'string', 'string'}];
end

% Initialize table to store significant results
func_results = table('Size', [0 numel(varTypes)], 'VariableTypes', varTypes, 'VariableNames', colNames);

% Filter to relevant ROI groups
basic_networks = roi_groups([1:9, 13:21, 26:32, 35:37], :);

switch level_of_analysis

% ==================== CONNECTOME ====================

case 'connectome'

    % Iterate over each survey cohort
    for cv_idx = 1:numel(survey_vars)

        cv_table = prop_stats.(survey_vars{cv_idx});
        pred_vars = fieldnames(cv_table);

        % Iterate through each response variable
        for pred_idx = 1:length(pred_vars)

            covariates_of_interest = all_stats.(survey_vars{cv_idx}).(pred_vars{pred_idx}).(prop_names{1}).Properties.RowNames;
            mdl_table = cv_table.(pred_vars{pred_idx});
    
            % Iterate through each predictor
            for prop_idx = 1:numel(prop_names)
    
                % Check if beta, model, and intercept p-values are significant (p <= 0.05)
                if ~strcmp(prop_names{prop_idx}, 'transitivity') && mdl_table.model_pvalue(prop_idx) <= 0.05 && mdl_table.qvalue(prop_idx) <= 0.05 && mdl_table.Intercept_pvalue(prop_idx) <= 0.05
                    significant_result_count = significant_result_count + 1;
    
                    % Create string of confidence intervals
                    std_beta_CI = ['[', num2str(round(mdl_table.std_beta_CI_low(prop_idx), 4)), ...
                                   ', ', num2str(round(mdl_table.std_beta_CI_up(prop_idx), 4)), ']'];
                    beta_CI = ['[', num2str(round(mdl_table.beta_CI_low(prop_idx), 4)), ', ', ...
                               num2str(round(mdl_table.beta_CI_up(prop_idx), 4)), ']'];
    
                    % Create new spreadsheet row
                    new_row = {pred_vars{pred_idx}, num2str(cv_idx), ...
                               mdl_table.Properties.RowNames{prop_idx}, ...
                               mdl_table.std_beta(prop_idx), std_beta_CI, ...
                               mdl_table.pvalue(prop_idx), mdl_table.qvalue(prop_idx), ...
                               mdl_table.model_pvalue(prop_idx), mdl_table.Intercept_pvalue(prop_idx), ...
                               mdl_table.regression_coef(prop_idx), beta_CI};
    
                    % Extract table of covariates for this model
                    covariate_tbl = all_stats.(survey_vars{cv_idx}).(pred_vars{pred_idx}).(mdl_table.Properties.RowNames{prop_idx});
    
                    % Find the indices where row names match the target names
                    [~, idx] = ismember(covariates_of_interest, covariate_tbl.Properties.RowNames);
    
                    % Create cells that will later be appended to the new spreadsheet row
                    covariate_stats = cell(1, 4);
                    
                    % Iterate over the covariates of interest
                    for cov = 1:length(idx)
                        cov_idx = idx(cov);
    
                        % Extract whether a covariate was significant
                        if covariate_tbl.qvalue(cov_idx) <= 0.05
                            % Add name of covariate
                            covariate_stats{1} = [covariate_stats{1} covariates_of_interest{cov} ', '];
                            
                            % Add adjusted p-value
                            qval = covariate_tbl.qvalue(cov_idx);
                            if qval < 0.0005
                                covariate_stats{2} = [covariate_stats{2} num2str(sprintf('%.2e', qval)) ', '];
                            else
                                covariate_stats{2} = [covariate_stats{2} num2str(round(qval, 4)) ', '];
                            end
                            
    
                            if ~isnan(covariate_tbl.std_beta(cov_idx))
                                % Add standardized beta
                                covariate_stats{3} = [covariate_stats{3} num2str(round(covariate_tbl.std_beta(cov_idx), 4)) ', '];
        
                                % Add standardized CI
                                covariate_stats{4} = [covariate_stats{4} '[', num2str(round(covariate_tbl.std_beta_CI_low(cov_idx), 4)), ...
                                       ', ', num2str(round(covariate_tbl.std_beta_CI_up(cov_idx), 4)), '], '];
                            else
                                % Add raw beta
                                covariate_stats{3} = [covariate_stats{3} num2str(round(covariate_tbl.regression_coef(cov_idx), 4)) ', '];
        
                                % Add raw CI
                                covariate_stats{4} = [covariate_stats{4} '[', num2str(round(covariate_tbl.beta_CI_low(cov_idx), 4)), ...
                                       ', ', num2str(round(covariate_tbl.beta_CI_up(cov_idx), 4)), '], '];
                            end
                        end
                    end
                    
                    % Remove trailing commas if present
                    if ~isempty(covariate_stats{1})
                        covariate_stats{1} = covariate_stats{1}(1:end-2);
                        covariate_stats{2} = covariate_stats{2}(1:end-2);
                        covariate_stats{3} = covariate_stats{3}(1:end-2);
                        covariate_stats{4} = covariate_stats{4}(1:end-2);
                    % Add empty strings if cell are empty
                    else
                        covariate_stats{1} = '';
                        covariate_stats{2} = '';
                        covariate_stats{3} = '';
                        covariate_stats{4} = '';
                    end
    
                    % % Gather statistics for the interaction term
                    % if do_interaction
                    %     interaction_stats = cell(1, 4);
                    %     interaction_stats{1} = 'Not Significant';
                    %     if covariate_tbl.qvalue(interaction_idx) <= 0.05
                    %         interaction_stats{1} = 'Significant';
                    %     end
                    %     interaction_stats{2} = num2str(round(covariate_tbl.std_beta(interaction_idx), 4));
                    %     interaction_stats{3} = ['[', num2str(round(covariate_tbl.std_beta_CI_low(interaction_idx), 4)), ...
                    %                             ', ', num2str(round(covariate_tbl.std_beta_CI_up(interaction_idx), 4)), ']'];
                    %     interaction_stats{4} = num2str(round(covariate_tbl.qvalue(interaction_idx), 4));
                    % 
                    %     new_row = [new_row interaction_stats];
                    % end
    
                    % Append covariate cells to the new spreadsheet row
                    new_row = [new_row covariate_stats];
    
                    % Append mixed effect statistics if applicable
                    if lme
                        new_row = [new_row {mdl_table.lme_intercept_sig(prop_idx), ...
                                   mdl_table.lme_intercept_CI(prop_idx), mdl_table.lme_slope_sig(prop_idx), ...
                                   mdl_table.lme_slope_CI(prop_idx)}];
                    end
    
                    % Add row to significant results table
                    func_results = [func_results; new_row];
                end            
            end
        end
    end

% ==================== NETWORK ====================

case 'network'

    % Iterate over each survey cohort
    for cv_idx = 1:numel(survey_vars)

        cv_table = prop_stats.(survey_vars{cv_idx});
        pred_vars = fieldnames(cv_table);

        % Iterate through each response variable
        for pred_idx = 1:length(pred_vars)
            pred_struct = cv_table.(pred_vars{pred_idx});
            covariates_of_interest = all_stats.(survey_vars{cv_idx}).(pred_vars{pred_idx}).(network_names{1}).(prop_names{1}).Properties.RowNames;
            
            % Iterate through each predictor
            for prop_idx = 1:numel(prop_names)
        
                % Iterate through each network
                for n = 1:numel(network_names)
                
                    mdl_table = pred_struct.(network_names{n});
        
                    % Check if beta, model, and intercept p-values are significant (p <= 0.05)
                    if ~strcmp(prop_names{prop_idx}, 'transitivity') && mdl_table.model_pvalue(prop_idx) <= 0.05 && mdl_table.qvalue(prop_idx) <= 0.05 && mdl_table.Intercept_pvalue(prop_idx) <= 0.05
                        significant_result_count = significant_result_count + 1;
    
                        % Create string of confidence intervals
                        std_beta_CI = ['[', num2str(round(mdl_table.std_beta_CI_low(prop_idx), 4)), ...
                                       ', ', num2str(round(mdl_table.std_beta_CI_up(prop_idx), 4)), ']'];
                        beta_CI = ['[', num2str(round(mdl_table.beta_CI_low(prop_idx), 4)), ', ', ...
                                   num2str(round(mdl_table.beta_CI_up(prop_idx), 4)), ']'];
    
                        % Create new spreadsheet row
                        new_row = {pred_vars{pred_idx}, num2str(cv_idx), ...
                                   mdl_table.Properties.RowNames{prop_idx}, network_names{n}, ...
                                   mdl_table.std_beta(prop_idx), std_beta_CI, ...
                                   mdl_table.pvalue(prop_idx), mdl_table.qvalue(prop_idx), ...
                                   mdl_table.model_pvalue(prop_idx), mdl_table.Intercept_pvalue(prop_idx), ...
                                   mdl_table.regression_coef(prop_idx), beta_CI};
        
                        % Extract table of covariates for this model
                        covariate_tbl = all_stats.(survey_vars{cv_idx}).(pred_vars{pred_idx}).(network_names{n}).(mdl_table.Properties.RowNames{prop_idx});
        
                        % Find the indices where row names match the target names
                        [~, idx] = ismember(covariates_of_interest, covariate_tbl.Properties.RowNames);
        
                        % Create cells that will later be appended to the new spreadsheet row
                        covariate_stats = cell(1, 4);
                        
                        % Iterate over the covariates of interest
                        for cov = 1:length(idx)
                            cov_idx = idx(cov);
        
                            % Extract whether a covariate was significant
                            if covariate_tbl.qvalue(cov_idx) <= 0.05
                                % Add name of covariate
                                covariate_stats{1} = [covariate_stats{1} covariates_of_interest{cov} ', '];
    
                                % Add adjusted p-value
                                qval = covariate_tbl.qvalue(cov_idx);
                                if qval < 0.0005
                                    covariate_stats{2} = [covariate_stats{2} num2str(sprintf('%.2e', qval)) ', '];
                                else
                                    covariate_stats{2} = [covariate_stats{2} num2str(round(qval, 4)) ', '];
                                end
        
                                if ~isnan(covariate_tbl.std_beta(cov_idx))
                                    % Add standardized beta
                                    covariate_stats{3} = [covariate_stats{3} num2str(round(covariate_tbl.std_beta(cov_idx), 4)) ', '];
            
                                    % Add standardized CI
                                    covariate_stats{4} = [covariate_stats{4} '[', num2str(round(covariate_tbl.std_beta_CI_low(cov_idx), 4)), ...
                                           ', ', num2str(round(covariate_tbl.std_beta_CI_up(cov_idx), 4)), '], '];
                                else
                                    % Add raw beta
                                    covariate_stats{3} = [covariate_stats{3} num2str(round(covariate_tbl.regression_coef(cov_idx), 4)) ', '];
            
                                    % Add raw CI
                                    covariate_stats{4} = [covariate_stats{4} '[', num2str(round(covariate_tbl.beta_CI_low(cov_idx), 4)), ...
                                           ', ', num2str(round(covariate_tbl.beta_CI_up(cov_idx), 4)), '], '];
                                end
                            end
                        end
                        
                        % Remove trailing commas if present
                        if ~isempty(covariate_stats{1})
                            covariate_stats{1} = covariate_stats{1}(1:end-2);
                            covariate_stats{2} = covariate_stats{2}(1:end-2);
                            covariate_stats{3} = covariate_stats{3}(1:end-2);
                            covariate_stats{4} = covariate_stats{4}(1:end-2);
                        % Add empty strings if cell are empty
                        else
                            covariate_stats{1} = '';
                            covariate_stats{2} = '';
                            covariate_stats{3} = '';
                            covariate_stats{4} = '';
                        end
    
                        % Gather statistics for the interaction term
                        % if do_interaction
                        %     interaction_stats = cell(1, 4);
                        %     interaction_stats{1} = 'Not Significant';
                        %     if covariate_tbl.qvalue(interaction_idx) <= 0.05
                        %         interaction_stats{1} = 'Significant';
                        %     end
                        %     interaction_stats{2} = num2str(round(covariate_tbl.std_beta(interaction_idx), 4));
                        %     interaction_stats{3} = ['[', num2str(round(covariate_tbl.std_beta_CI_low(interaction_idx), 4)), ...
                        %                             ', ', num2str(round(covariate_tbl.std_beta_CI_up(interaction_idx), 4)), ']'];
                        %     interaction_stats{4} = num2str(round(covariate_tbl.qvalue(interaction_idx), 4));
                        % 
                        %     new_row = [new_row interaction_stats];
                        % end
        
                        % Append covariate cells to the new spreadsheet row
                        new_row = [new_row covariate_stats];
    
                        % Append mixed effect statistics if applicable
                        if lme
                            new_row = [new_row {mdl_table.lme_intercept_sig(prop_idx), ...
                                       mdl_table.lme_intercept_CI(prop_idx), mdl_table.lme_slope_sig(prop_idx), ...
                                       mdl_table.lme_slope_CI(prop_idx)}];
                        end
        
                        % Add row to significant results table
                        func_results = [func_results; new_row];
                    end
                end
            end
        end
    end

% ==================== NODE ====================

case 'node'   

    % Iterate over each survey cohort
    for cv_idx = 1:numel(survey_vars)

        cv_table = prop_stats.(survey_vars{cv_idx});
        pred_vars = fieldnames(cv_table);

        % Iterate through each response variable
        for pred_idx = 1:length(pred_vars)
            % disp([num2str(cv_idx) ': ' pred_vars{pred_idx}])

            covariates_of_interest = all_stats.(survey_vars{cv_idx}).(pred_vars{pred_idx}).(prop_names{1}).(node_names{1}).Properties.RowNames;
            pred_struct = cv_table.(pred_vars{pred_idx});
            
            % Iterate through each predictor
            for prop_idx = 1:numel(prop_names)
    
                mdl_table = pred_struct.(prop_names{prop_idx});
        
                % Iterate through each network
                for n = 1:numel(node_names)
                
                    % Check if beta, model, and intercept p-values are significant (p <= 0.05)
                    if mdl_table.model_pvalue(n) <= 0.05 && mdl_table.qvalue(n) <= 0.05 && mdl_table.Intercept_pvalue(n) <= 0.05
                        significant_result_count = significant_result_count + 1;
    
                        % Create string of confidence intervals
                        std_beta_CI = ['[', num2str(round(mdl_table.std_beta_CI_low(n), 4)), ...
                                       ', ', num2str(round(mdl_table.std_beta_CI_up(n), 4)), ']'];
                        beta_CI = ['[', num2str(round(mdl_table.beta_CI_low(n), 4)), ', ', ...
                                   num2str(round(mdl_table.beta_CI_up(n), 4)), ']'];
    
                        % Find network that node is part of
                        node_network = basic_networks.ROIName(cellfun(@(x) ismember(n, x), basic_networks.Indices));
                        node_network = node_network(1);
    
                        % Create new spreadsheet row
                        new_row = {pred_vars{pred_idx}, num2str(cv_idx), ...
                                   prop_names{prop_idx}, ...
                                   num2str(n), node_network, ...
                                   mdl_table.std_beta(n), std_beta_CI, ...
                                   mdl_table.pvalue(n), mdl_table.qvalue(n), ...
                                   mdl_table.model_pvalue(n), mdl_table.Intercept_pvalue(n), ...
                                   mdl_table.regression_coef(n), beta_CI};
        
                        % Extract table of covariates for this model
                        covariate_tbl = all_stats.(survey_vars{cv_idx}).(pred_vars{pred_idx}).(prop_names{prop_idx}).(mdl_table.Properties.RowNames{n});
        
                        % Find the indices where row names match the target names
                        [~, idx] = ismember(covariates_of_interest, covariate_tbl.Properties.RowNames);
        
                        % Create cells that will later be appended to the new spreadsheet row
                        covariate_stats = cell(1, 4);
                        
                        % Iterate over the covariates of interest
                        for cov = 1:length(idx)
                            cov_idx = idx(cov);
        
                            % Extract whether a covariate was significant
                            if covariate_tbl.qvalue(cov_idx) <= 0.05
                                % Add name of covariate
                                covariate_stats{1} = [covariate_stats{1} covariates_of_interest{cov} ', '];
    
                                % Add adjusted p-value
                                qval = covariate_tbl.qvalue(cov_idx);
                                if qval < 0.0005
                                    covariate_stats{2} = [covariate_stats{2} num2str(sprintf('%.2e', qval)) ', '];
                                else
                                    covariate_stats{2} = [covariate_stats{2} num2str(round(qval, 4)) ', '];
                                end
        
                                if ~isnan(covariate_tbl.std_beta(cov_idx))
                                    % Add standardized beta
                                    covariate_stats{3} = [covariate_stats{3} num2str(round(covariate_tbl.std_beta(cov_idx), 4)) ', '];
            
                                    % Add standardized CI
                                    covariate_stats{4} = [covariate_stats{4} '[', num2str(round(covariate_tbl.std_beta_CI_low(cov_idx), 4)), ...
                                           ', ', num2str(round(covariate_tbl.std_beta_CI_up(cov_idx), 4)), '], '];
                                else
                                    % Add raw beta
                                    covariate_stats{3} = [covariate_stats{3} num2str(round(covariate_tbl.regression_coef(cov_idx), 4)) ', '];
            
                                    % Add raw CI
                                    covariate_stats{4} = [covariate_stats{4} '[', num2str(round(covariate_tbl.beta_CI_low(cov_idx), 4)), ...
                                           ', ', num2str(round(covariate_tbl.beta_CI_up(cov_idx), 4)), '], '];
                                end
                            end
                        end
                        
                        % Remove trailing commas if present
                        if ~isempty(covariate_stats{1})
                            covariate_stats{1} = covariate_stats{1}(1:end-2);
                            covariate_stats{2} = covariate_stats{2}(1:end-2);
                            covariate_stats{3} = covariate_stats{3}(1:end-2);
                            covariate_stats{4} = covariate_stats{4}(1:end-2);
                        % Add empty strings if cell are empty
                        else
                            covariate_stats{1} = '';
                            covariate_stats{2} = '';
                            covariate_stats{3} = '';
                            covariate_stats{4} = '';
                        end
    
                        % Gather statistics for the interaction term
                        % if do_interaction
                        %     interaction_stats = cell(1, 4);
                        %     interaction_stats{1} = 'Not Significant';
                        %     if covariate_tbl.qvalue(interaction_idx) <= 0.05
                        %         interaction_stats{1} = 'Significant';
                        %     end
                        %     interaction_stats{2} = num2str(round(covariate_tbl.std_beta(interaction_idx), 4));
                        %     interaction_stats{3} = ['[', num2str(round(covariate_tbl.std_beta_CI_low(interaction_idx), 4)), ...
                        %                             ', ', num2str(round(covariate_tbl.std_beta_CI_up(interaction_idx), 4)), ']'];
                        %     interaction_stats{4} = num2str(round(covariate_tbl.qvalue(interaction_idx), 4));
                        % 
                        %     new_row = [new_row interaction_stats];
                        % end
        
                        % Append covariate cells to the new spreadsheet row
                        new_row = [new_row covariate_stats];
    
                        % Append mixed effect statistics if applicable
                        if lme
                            new_row = [new_row {mdl_table.lme_intercept_sig(n), ...
                                       mdl_table.lme_intercept_CI(n), mdl_table.lme_slope_sig(n), ...
                                       mdl_table.lme_slope_CI(n)}];
                        end
        
                        % Add row to significant results table
                        func_results = [func_results; new_row];
                    end
                end
            end
        end
    end
end

% Save Excel file
output_dir = fileparts(outputfile);
if ~exist(output_dir, 'dir')
    mkdir(output_dir);
end
writetable(func_results, outputfile, 'Sheet', tabname);
disp([num2str(significant_result_count), ' significant results.']);
disp(['Saved to ' outputfile]);

end
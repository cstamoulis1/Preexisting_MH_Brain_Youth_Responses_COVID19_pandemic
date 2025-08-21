function find_significance_PathCD_struc(inputfile, outputfile, lme, tabname)

% Load model data
models = struct;

% Merge 7 sub-cohorts into one structure
for cv_idx = 1:7
    cv_models = load(strrep(inputfile, '.mat', ['_cv' num2str(cv_idx) '.mat'])).models;
    models.prop_stats.(['survey_' num2str(cv_idx)]) = cv_models.prop_stats;
    models.all_stats.(['survey_' num2str(cv_idx)]) = cv_models.all_stats;
end

prop_stats = models.prop_stats;
all_stats = models.all_stats;

% Get the field names (response variables) of the struct 
survey_vars = fieldnames(prop_stats);
resp_vars = fieldnames(prop_stats.(survey_vars{1}));
all_regions = fieldnames(prop_stats.(survey_vars{1}).(resp_vars{1}));
cort_regions = all_regions(1:68);
prop_names = prop_stats.(survey_vars{1}).(resp_vars{1}).(all_regions{1}).Properties.RowNames;

% Get index of interaction term in the all_stats table
interaction_idx = find(contains(all_stats.(survey_vars{1}).(resp_vars{1}).(all_regions{1}).(prop_names{1}).Properties.RowNames, '_x_'));

% Row names for Excel output
colNames = {'Outcome', 'Survey', 'Predictor', 'Region', 'β (std)', ...
    'β CI (std)', 'β p-value (raw)', 'β p-value (adj)', ...
    'Model p-value', 'Intercept p-value',  'β (raw)', 'β CI (raw)'};

varTypes = {'string', 'double', 'string', 'string', 'double', 'string', 'double', ...
    'double', 'double', 'double', 'double', 'string'};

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
struc_results = table('Size', [0 numel(varTypes)], 'VariableTypes', varTypes, 'VariableNames', colNames);

% Dictionary for translating DK regions
decoded_regions = {
    'lh-banks-of-superior-temporal-sulcus', 'lh-caudalanteriorcingulate', ...
    'lh-caudalmiddlefrontal', 'lh-cuneus', 'lh-entorhinal', 'lh-fusiform', ...
    'lh-inferiorparietal', 'lh-inferiortemporal', 'lh-isthmuscingulate', ...
    'lh-lateraloccipital', 'lh-lateralorbitofrontal', 'lh-lingual', ...
    'lh-medialorbitofrontal', 'lh-middletemporal', 'lh-parahippocampal', ...
    'lh-paracentral', 'lh-parsopercularis', 'lh-parsorbitalis', ...
    'lh-parstriangularis', 'lh-pericalcarine', 'lh-postcentral', ...
    'lh-posteriorcingulate', 'lh-precentral', 'lh-parsopercularis', ...
    'lh-rostralanteriorcingulate', 'lh-rostralmiddlefrontal', ...
    'lh-superiorfrontal', 'lh-superiorparietal', 'lh-superiortemporal', ...
    'lh-supramarginal', 'lh-frontalpole', 'lh-temporalpole', ...
    'lh-transversetemporal', 'lh-insula', ...
    'rh-banks-of-superior-temporal-sulcus', 'rh-caudalanteriorcingulate', ...
    'rh-caudalmiddlefrontal', 'rh-cuneus', 'rh-entorhinal', 'rh-fusiform', ...
    'rh-inferiorparietal', 'rh-inferiortemporal', 'rh-isthmuscingulate', ...
    'rh-lateraloccipital', 'rh-lateralorbitofrontal', 'rh-lingual', ...
    'rh-medialorbitofrontal', 'rh-middletemporal', 'rh-parahippocampal', ...
    'rh-paracentral', 'rh-parsopercularis', 'rh-parsorbitalis', ...
    'rh-parstriangularis', 'rh-pericalcarine', 'rh-postcentral', ...
    'rh-posteriorcingulate', 'rh-precentral', 'rh-parsopercularis', ...
    'rh-rostralanteriorcingulate', 'rh-rostralmiddlefrontal', ...
    'rh-superiorfrontal', 'rh-superiorparietal', 'rh-superiortemporal', ...
    'rh-supramarginal', 'rh-frontalpole', 'rh-temporalpole', ...
    'rh-transversetemporal', 'rh-insula', 'left-cerebral-white-matter', ...
    'left-lateral-ventricle', 'left-inf-lat-vent', ...
    'left-cerebellum-white-matter', 'left-cerebellum-cortex', ...
    'left-thalamus-proper', 'left-caudate', 'left-putamen', ...
    'left-pallidum', 'third-ventricle', 'fourth-ventricle', 'brain-stem', ...
    'left-hippocampus', 'left-amygdala', 'csf', 'left-accumbens-area', ...
    'left-ventraldc', 'right-cerebral-white-matter', ...
    'right-lateral-ventricle', 'right-inf-lat-vent', ...
    'right-cerebellum-white-matter', 'right-cerebellum-cortex', ...
    'right-thalamus-proper', 'right-caudate', 'right-putamen', ...
    'right-pallidum', 'right-hippocampus', 'right-amygdala', ...
    'right-accumbens area', 'right-ventraldc'
    };

region_map = containers.Map(all_regions, decoded_regions);

significant_result_count = 0;

% Iterate through each survey
for cv_idx = 1:numel(survey_vars)

    resp_vars = fieldnames(prop_stats.(survey_vars{cv_idx}));

    % Iterate through each response variable
    for resp_idx = 1:length(resp_vars)
        resp_struct = prop_stats.(survey_vars{cv_idx}).(resp_vars{resp_idx});
    
        % Iterate through each predictor
        for prop_idx = 1:numel(prop_names)
    
            prop_name = prop_names{prop_idx};

            % Iterate through each region
            for reg_idx = 1:numel(all_regions)

                region_name = all_regions{reg_idx};
                mdl_table = resp_struct.(region_name);

                mdl_prop_idx = find(ismember(mdl_table.Properties.RowNames, prop_name));

                % Check if result is significant
                if ~isempty(mdl_prop_idx) && mdl_table.model_pvalue(mdl_prop_idx) <= 0.05 && mdl_table.qvalue(mdl_prop_idx) <= 0.05 && mdl_table.Intercept_pvalue(mdl_prop_idx) <= 0.05
                    significant_result_count = significant_result_count + 1;

                    % Create strings of confidence intervals
                    std_beta_CI = ['[', num2str(round(mdl_table.std_beta_CI_low(mdl_prop_idx), 4)), ...
                        ', ', num2str(round(mdl_table.std_beta_CI_up(mdl_prop_idx), 4)), ']'];
                    beta_CI = ['[', num2str(round(mdl_table.beta_CI_low(mdl_prop_idx), 4)), ', ', ...
                        num2str(round(mdl_table.beta_CI_up(mdl_prop_idx), 4)), ']'];

                    % Create new spreadsheet row
                    new_row = {resp_vars{resp_idx}, str2double(regexp(survey_vars{cv_idx}, '\d+', 'match')), ...
                        prop_name, region_map(region_name), ...
                        mdl_table.std_beta(mdl_prop_idx), std_beta_CI, ...
                        mdl_table.pvalue(mdl_prop_idx), mdl_table.qvalue(mdl_prop_idx), ...
                        mdl_table.model_pvalue(mdl_prop_idx), mdl_table.Intercept_pvalue(mdl_prop_idx), ...
                        mdl_table.regression_coef(mdl_prop_idx), beta_CI};

                    covariate_tbl = all_stats.(survey_vars{cv_idx}).(resp_vars{resp_idx}).(region_name).(prop_name);
                    adj_stats = cell(1, 4);

                    for cov_idx = 1:numel(covariate_tbl.Properties.RowNames)
                        % Get adjustment beta if significant
                        if covariate_tbl.qvalue(cov_idx) <= 0.05

                            % Add name of covariate
                            adj_stats{1} = [adj_stats{1} covariate_tbl.Properties.RowNames{cov_idx} ', '];

                            % Add adjusted p-value
                            qval = covariate_tbl.qvalue(cov_idx);
                            if qval < 0.0005
                                adj_stats{2} = [adj_stats{2} num2str(sprintf('%.2e', qval)) ', '];
                            else
                                adj_stats{2} = [adj_stats{2} num2str(round(qval, 4)) ', '];
                            end

                            if ~isnan(covariate_tbl.std_beta(cov_idx))
                                % Add standardized beta
                                adj_stats{3} = [adj_stats{3} num2str(round(covariate_tbl.std_beta(cov_idx), 4)) ', '];

                                % Add standardized CI
                                adj_stats{4} = [adj_stats{4} '[', num2str(round(covariate_tbl.std_beta_CI_low(cov_idx), 4)), ...
                                    ', ', num2str(round(covariate_tbl.std_beta_CI_up(cov_idx), 4)), '], '];
                            else
                                % Add raw beta
                                adj_stats{3} = [adj_stats{3} num2str(round(covariate_tbl.regression_coef(cov_idx), 4)) ', '];

                                % Add raw CI
                                adj_stats{4} = [adj_stats{4} '[', num2str(round(covariate_tbl.beta_CI_low(cov_idx), 4)), ...
                                    ', ', num2str(round(covariate_tbl.beta_CI_up(cov_idx), 4)), '], '];
                            end
                        end
                    end

                    % Remove trailing commas if present
                    if ~isempty(adj_stats{1})
                        adj_stats{1} = adj_stats{1}(1:end-2);
                        adj_stats{2} = adj_stats{2}(1:end-2);
                        adj_stats{3} = adj_stats{3}(1:end-2);
                        adj_stats{4} = adj_stats{4}(1:end-2);
                        % Add empty strings if cell are empty
                    else
                        adj_stats{1} = '';
                        adj_stats{2} = '';
                        adj_stats{3} = '';
                        adj_stats{4} = '';
                    end

                    % Append covariate cells to the new spreadsheet row
                    new_row = [new_row adj_stats];
                    
                    % Append mixed effect statistics if applicable
                    if lme
                        new_row = [new_row {mdl_table.lme_intercept_sig(mdl_prop_idx), ...
                            mdl_table.lme_intercept_CI(mdl_prop_idx), mdl_table.lme_slope_sig(mdl_prop_idx), ...
                            mdl_table.lme_slope_CI(mdl_prop_idx)}];
                    end

                    % Add row to significant results table
                    struc_results = [struc_results; new_row];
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
writetable(struc_results, outputfile, 'Sheet', tabname);
disp([num2str(significant_result_count), ' significant results.']);
disp(['Saved to ' outputfile]);

end
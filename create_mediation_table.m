% This function produces an Excel sheet containing mediation results.
% Set brain_mh_interactions = true if assessing interaction results instead.

function output_tbl = create_mediation_table(inputfile, brain_mh_interactions)

% STRUCTURAL
if contains(inputfile, 'struc')

    try
        models = load(inputfile).models;
    catch
        models = struct;
        for cv_idx = 1:7
            % disp(num2str(cv_idx));
            if contains(inputfile, 'cohortA')
                cv_models = load(strrep(inputfile, 'cohortA', ['cohortA_cv' num2str(cv_idx)])).models;
            else
                cv_models = load(strrep(inputfile, 'cohortB', ['cohortB_cv' num2str(cv_idx)])).models;
            end
            models.prop_stats.(['survey_' num2str(cv_idx)]) = cv_models.prop_stats;
            models.all_stats.(['survey_' num2str(cv_idx)]) = cv_models.all_stats;
        end
    end

    prop_stats = models.prop_stats;
    all_stats = models.all_stats;
    
    survey_vars = fieldnames(prop_stats);

    % Create table
    if brain_mh_interactions
        colNames = {'Outcome', 'Survey', 'Mediation', 'MH Predictor', 'MH Significant?', ...
                'MH β p-value (adj)', 'MH β (std)', 'MH β CI (std)',   ...
                'Network', 'Brain Property', 'Brain Significant?', 'Brain β p-value (adj)', 'Brain β (std)', ...
                'Brain β CI (std)', 'Ixn Significant?', 'Ixn β p-value (adj)', 'Ixn β (std)', ...
                'Ixn β CI (std)'};
    
        varTypes = {'string', 'string', 'string', 'string', 'string', 'string', ...
                    'string', 'string', 'string', 'string', 'string', 'string', ...
                    'string', 'string', 'string', 'string', 'string', 'string'};
    else
        colNames = {'Outcome', 'Survey', 'Mediation', 'MH Predictor', 'MH Significant?', ...
                'MH β p-value (adj)', 'MH β (std)', 'MH β CI (std)',   ...
                'Region', 'Brain Property', 'Significant?', 'β p-value (adj)', 'β (std)', ...
                'β CI (std)'};
    
        varTypes = {'string', 'string', 'string', 'string', 'string', 'string', ...
                    'string', 'string', 'string', 'string', 'string', 'string', ...
                    'string', 'string'};
    end

    output_tbl = table('Size', [0 numel(varTypes)], 'VariableTypes', varTypes, 'VariableNames', colNames);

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

    resp_vars = fieldnames(prop_stats.(survey_vars{1}));
    all_regions = fieldnames(prop_stats.(survey_vars{1}).(resp_vars{1}));
    
    region_map = containers.Map(all_regions, decoded_regions);

    for cv_idx = 1:numel(survey_vars)
    
        survey_var = survey_vars{cv_idx};
        cv_prop_stats = prop_stats.(survey_var);
        cv_all_stats = all_stats.(survey_var);
    
        resp_vars = fieldnames(cv_prop_stats);
    
        for resp_idx = 1:numel(resp_vars)
    
            resp_var = resp_vars{resp_idx};
            resp_prop_stats = cv_prop_stats.(resp_var);
            resp_all_stats = cv_all_stats.(resp_var);

            regions = fieldnames(resp_prop_stats);

            for reg_idx = 1:numel(regions)

                region = regions{reg_idx};
                prop_table = resp_prop_stats.(region);
                reg_all_stats = resp_all_stats.(region);

                prop_vars = fieldnames(reg_all_stats);

                for prop_idx = 1:numel(prop_vars)

                    prop = prop_vars{prop_idx};
                    cov_table = reg_all_stats.(prop);

                    if prop_table.model_pvalue(prop_idx) <= 0.05 && prop_table.Intercept_pvalue(prop_idx) <= 0.05

                        % Check significance of pre-pandemic MH
                        mh_sig = cov_table.qvalue(end) <= 0.05;
                        if mh_sig
                            mh_sig_str = 'YES';
                        else
                            mh_sig_str = 'NO';
                        end

                        % Check significance of brain prop
                        prop_sig = prop_table.qvalue(prop_idx) <= 0.05;
                        if prop_sig
                            prop_sig_str = 'YES';
                        else
                            prop_sig_str = 'NO';
                        end

                        % Check significance of interaction
                        if brain_mh_interactions
                            ixn_sig = cov_table.qvalue(end-1) <= 0.05;
                            if ixn_sig
                                ixn_sig_str = 'YES';
                            else
                                ixn_sig_str = 'NO';
                            end
                        end

                        if brain_mh_interactions
                            % filter_method = ixn_sig && mh_sig && prop_sig;
                            filter_method = ixn_sig || mh_sig || prop_sig;
                        else
                            filter_method = mh_sig || prop_sig;
                        end

                        if filter_method

                            if mh_sig && ~prop_sig
                                mediation = "NONE";
                            elseif mh_sig && prop_sig
                                mediation = "PARTIAL";
                            elseif ~mh_sig && prop_sig
                                mediation = "FULL";
                            else
                                mediation = " ";
                            end

                            new_row = {resp_var, strrep(survey_var, 'survey_', ''), ...
                                    mediation, cov_table.Properties.RowNames{end}, mh_sig_str};

                            % Create strings of confidence intervals
                            mh_beta_CI = ['[', num2str(round(cov_table.std_beta_CI_low(end), 3)), ...
                                ', ', num2str(round(cov_table.std_beta_CI_up(end), 3)), ']'];
                            prop_beta_CI = ['[', num2str(round(prop_table.std_beta_CI_low(prop_idx), 3)), ...
                                ', ', num2str(round(prop_table.std_beta_CI_up(prop_idx), 3)), ']'];

                            if brain_mh_interactions
                                ixn_beta_CI = ['[', num2str(round(cov_table.std_beta_CI_low(end-1), 3)), ...
                                    ', ', num2str(round(cov_table.std_beta_CI_up(end-1), 3)), ']'];
                            end

                            if mh_sig
                                new_row = [new_row {num2str(cov_table.qvalue(end)), ...
                                                    num2str(cov_table.std_beta(end)), ...
                                                    mh_beta_CI}];
                            else
                                new_row = [new_row {' ', ' ', ' '}];
                            end

                            new_row = [new_row {region_map(region), prop, prop_sig_str}];

                            if prop_sig
                                new_row = [new_row {num2str(prop_table.qvalue(prop_idx)), ...
                                                    num2str(prop_table.std_beta(prop_idx)), ...
                                                    prop_beta_CI}];
                            else
                                new_row = [new_row {' ', ' ', ' '}];
                            end

                            if brain_mh_interactions
                                new_row = [new_row {ixn_sig_str}];
                                if ixn_sig
                                    new_row = [new_row {num2str(cov_table.qvalue(end-1)), ...
                                                        num2str(cov_table.std_beta(end-1)), ...
                                                        ixn_beta_CI}];
                                else
                                    new_row = [new_row {' ', ' ', ' '}];
                                end
                            end

                            output_tbl = [output_tbl; new_row];

                        end
                        
                    end

                end

            end
    
        end
    
    end

% CONNECTOME
elseif contains(inputfile, 'connectome')

    models = struct;
    for cv_idx = 1:7
        if contains(inputfile, 'cohortA')
            cv_models = load(strrep(inputfile, 'cohortA', ['cohortA_cv' num2str(cv_idx)])).models;
        else
            cv_models = load(strrep(inputfile, 'cohortB', ['cohortB_cv' num2str(cv_idx)])).models;
        end
        models.prop_stats.(['survey_' num2str(cv_idx)]) = cv_models.prop_stats;
        models.all_stats.(['survey_' num2str(cv_idx)]) = cv_models.all_stats;
    end

    prop_stats = models.prop_stats;
    all_stats = models.all_stats;
    
    survey_vars = fieldnames(prop_stats);

    % Create table
    colNames = {'Outcome', 'Survey', 'Mediation', 'MH Predictor', 'MH Significant?', ...
                'MH β p-value (adj)', 'MH β (std)', 'MH β CI (std)',   ...
                'Brain Property', 'Significant?', 'β p-value (adj)', 'β (std)', ...
                'β CI (std)'};
    
    varTypes = {'string', 'string', 'string', 'string', 'string', 'string', ...
                'string', 'string', 'string', 'string', 'string', 'string', ...
                'string'};

    output_tbl = table('Size', [0 numel(varTypes)], 'VariableTypes', varTypes, 'VariableNames', colNames);
    
    for cv_idx = 1:numel(survey_vars)
    
        survey_var = survey_vars{cv_idx};
        cv_prop_stats = prop_stats.(survey_var);
        cv_all_stats = all_stats.(survey_var);
    
        resp_vars = fieldnames(cv_prop_stats);
    
        for resp_idx = 1:numel(resp_vars)
    
            resp_var = resp_vars{resp_idx};
            prop_table = cv_prop_stats.(resp_var);
            resp_all_stats = cv_all_stats.(resp_var);
            prop_vars = fieldnames(resp_all_stats);

            for prop_idx = 1:numel(prop_vars)

                prop = prop_vars{prop_idx};
                cov_table = resp_all_stats.(prop);

                if prop_table.model_pvalue(prop_idx) <= 0.05 && prop_table.Intercept_pvalue(prop_idx) <= 0.05 && ~strcmp(prop, 'transitivity')

                    % Check significance of pre-pandemic MH
                    mh_sig = cov_table.qvalue(end) <= 0.05;
                    if mh_sig
                        mh_sig_str = 'YES';
                    else
                        mh_sig_str = 'NO';
                    end

                    % Check significance of brain prop
                    prop_sig = prop_table.qvalue(prop_idx) <= 0.05;
                    if prop_sig
                        prop_sig_str = 'YES';
                    else
                        prop_sig_str = 'NO';
                    end

                    if mh_sig || prop_sig

                        if mh_sig && ~prop_sig
                            mediation = "NONE";
                        elseif mh_sig && prop_sig
                            mediation = "PARTIAL";
                        elseif ~mh_sig && prop_sig
                            mediation = "FULL";
                        end

                        new_row = {resp_var, strrep(survey_var, 'survey_', ''), ...
                                mediation, cov_table.Properties.RowNames{end}, mh_sig_str};

                        % Create strings of confidence intervals
                        mh_beta_CI = ['[', num2str(round(cov_table.std_beta_CI_low(end), 3)), ...
                            ', ', num2str(round(cov_table.std_beta_CI_up(end), 3)), ']'];
                        prop_beta_CI = ['[', num2str(round(prop_table.std_beta_CI_low(prop_idx), 3)), ...
                            ', ', num2str(round(prop_table.std_beta_CI_up(prop_idx), 3)), ']'];

                        if mh_sig
                            new_row = [new_row {num2str(cov_table.qvalue(end)), ...
                                                num2str(cov_table.std_beta(end)), ...
                                                mh_beta_CI}];
                        else
                            new_row = [new_row {' ', ' ', ' '}];
                        end

                        new_row = [new_row {prop, prop_sig_str}];

                        if prop_sig
                            new_row = [new_row {num2str(prop_table.qvalue(prop_idx)), ...
                                                num2str(prop_table.std_beta(prop_idx)), ...
                                                prop_beta_CI}];
                        else
                            new_row = [new_row {' ', ' ', ' '}];
                        end

                        output_tbl = [output_tbl; new_row];

                    end
                    
                end

            end
    
        end
    
    end

% NETWORK
elseif contains(inputfile, 'network')

    try
        models = load(inputfile).models;
    catch
        models = struct;
        for cv_idx = 1:7
            % disp(num2str(cv_idx));
            if contains(inputfile, 'cohortA')
                cv_models = load(strrep(inputfile, 'cohortA', ['cohortA_cv' num2str(cv_idx)])).models;
            else
                cv_models = load(strrep(inputfile, 'cohortB', ['cohortB_cv' num2str(cv_idx)])).models;
            end
            models.prop_stats.(['survey_' num2str(cv_idx)]) = cv_models.prop_stats;
            models.all_stats.(['survey_' num2str(cv_idx)]) = cv_models.all_stats;
        end
    end

    prop_stats = models.prop_stats;
    all_stats = models.all_stats;
    
    survey_vars = fieldnames(prop_stats);

    % Create table
    if brain_mh_interactions
        colNames = {'Outcome', 'Survey', 'Mediation', 'MH Predictor', 'MH Significant?', ...
                'MH β p-value (adj)', 'MH β (std)', 'MH β CI (std)',   ...
                'Network', 'Brain Property', 'Brain Significant?', 'Brain β p-value (adj)', 'Brain β (std)', ...
                'Brain β CI (std)', 'Ixn Significant?', 'Ixn β p-value (adj)', 'Ixn β (std)', ...
                'Ixn β CI (std)'};
    
        varTypes = {'string', 'string', 'string', 'string', 'string', 'string', ...
                    'string', 'string', 'string', 'string', 'string', 'string', ...
                    'string', 'string', 'string', 'string', 'string', 'string'};
    else
        colNames = {'Outcome', 'Survey', 'Mediation', 'MH Predictor', 'MH Significant?', ...
                'MH β p-value (adj)', 'MH β (std)', 'MH β CI (std)',   ...
                'Network', 'Property', 'Significant?', 'β p-value (adj)', 'β (std)', ...
                'β CI (std)'};
    
        varTypes = {'string', 'string', 'string', 'string', 'string', 'string', ...
                    'string', 'string', 'string', 'string', 'string', 'string', ...
                    'string', 'string'};
    end

    output_tbl = table('Size', [0 numel(varTypes)], 'VariableTypes', varTypes, 'VariableNames', colNames);
    
    for cv_idx = 1:numel(survey_vars)
    
        survey_var = survey_vars{cv_idx};
        cv_prop_stats = prop_stats.(survey_var);
        cv_all_stats = all_stats.(survey_var);
    
        resp_vars = fieldnames(cv_prop_stats);
    
        for resp_idx = 1:numel(resp_vars)
    
            resp_var = resp_vars{resp_idx};
            resp_prop_stats = cv_prop_stats.(resp_var);
            resp_all_stats = cv_all_stats.(resp_var);

            networks = fieldnames(resp_prop_stats);

            for net_idx = 1:numel(networks)

                network = networks{net_idx};
                prop_table = resp_prop_stats.(network);
                net_all_stats = resp_all_stats.(network);

                prop_vars = fieldnames(net_all_stats);

                for prop_idx = 1:numel(prop_vars)
    
                    prop = prop_vars{prop_idx};
                    cov_table = net_all_stats.(prop);
    
                    if prop_table.model_pvalue(prop_idx) <= 0.05 && prop_table.Intercept_pvalue(prop_idx) <= 0.05 && ~strcmp(prop, 'transitivity')
    
                        % Check significance of pre-pandemic MH
                        mh_sig = cov_table.qvalue(end) <= 0.05;
                        if mh_sig
                            mh_sig_str = 'YES';
                        else
                            mh_sig_str = 'NO';
                        end
    
                        % Check significance of brain prop
                        prop_sig = prop_table.qvalue(prop_idx) <= 0.05;
                        if prop_sig
                            prop_sig_str = 'YES';
                        else
                            prop_sig_str = 'NO';
                        end

                        % Check significance of interaction
                        if brain_mh_interactions
                            ixn_sig = cov_table.qvalue(end-1) <= 0.05;
                            if ixn_sig
                                ixn_sig_str = 'YES';
                            else
                                ixn_sig_str = 'NO';
                            end
                        end
                        
                        if brain_mh_interactions
                            filter_method = ixn_sig;% && mh_sig && prop_sig;
                        else
                            filter_method = mh_sig || prop_sig;
                        end

                        if filter_method
    
                            if mh_sig && ~prop_sig
                                mediation = "NONE";
                            elseif mh_sig && prop_sig
                                mediation = "PARTIAL";
                            elseif ~mh_sig && prop_sig
                                mediation = "FULL";
                            else
                                mediation = " ";
                            end
    
                            new_row = {resp_var, strrep(survey_var, 'survey_', ''), ...
                                    mediation, cov_table.Properties.RowNames{end}, mh_sig_str};
    
                            % Create strings of confidence intervals
                            mh_beta_CI = ['[', num2str(round(cov_table.std_beta_CI_low(end), 3)), ...
                                ', ', num2str(round(cov_table.std_beta_CI_up(end), 3)), ']'];
                            prop_beta_CI = ['[', num2str(round(prop_table.std_beta_CI_low(prop_idx), 3)), ...
                                ', ', num2str(round(prop_table.std_beta_CI_up(prop_idx), 3)), ']'];

                            if brain_mh_interactions
                                ixn_beta_CI = ['[', num2str(round(cov_table.std_beta_CI_low(end-1), 3)), ...
                                    ', ', num2str(round(cov_table.std_beta_CI_up(end-1), 3)), ']'];
                            end
    
                            if mh_sig
                                new_row = [new_row {num2str(cov_table.qvalue(end)), ...
                                                    num2str(cov_table.std_beta(end)), ...
                                                    mh_beta_CI}];
                            else
                                new_row = [new_row {' ', ' ', ' '}];
                            end
    
                            new_row = [new_row {network, prop, prop_sig_str}];
    
                            if prop_sig
                                new_row = [new_row {num2str(prop_table.qvalue(prop_idx)), ...
                                                    num2str(prop_table.std_beta(prop_idx)), ...
                                                    prop_beta_CI}];
                            else
                                new_row = [new_row {' ', ' ', ' '}];
                            end

                            if brain_mh_interactions
                                new_row = [new_row {ixn_sig_str}];
                                if ixn_sig
                                    new_row = [new_row {num2str(cov_table.qvalue(end-1)), ...
                                                        num2str(cov_table.std_beta(end-1)), ...
                                                        ixn_beta_CI}];
                                else
                                    new_row = [new_row {' ', ' ', ' '}];
                                end
                            end
    
                            output_tbl = [output_tbl; new_row];
    
                        end
                        
                    end

                end

            end
    
        end
    
    end

end

if brain_mh_interactions
    output_tbl.('Mediation') = [];
end

% output_tbl

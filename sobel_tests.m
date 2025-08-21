function sobel_tests(pathA_models, pathB_models, pathD_models, num_method, path_to_results, adjustment_vars, adjustment_var_labels)
%   Sobel test and determine partial or complete mediation
%   INPUT: 
%   pathA_models: string of the base filename for the path A models
%       - remove the cohort label from the file name to allow automatic 
%         loading of both cohorts, e.g., if you have files:
%             var_association_models_pathA_cohortA.mat
%             var_association_models_pathA_cohortB.mat
%         Set pathA_models to
%             'var_association_models_pathA_cohort'
%   pathB_models: string of the base filename for the path B models
%   pathD_models: string of the base filename for the path D models
%   num_method: numerator method 1 or 2 (2 was used in this analysis)
%   savedir: optional location to save results (from COOPERATION_STUDY)
%   savetag: similarly optional, for distinct naming
%
%   Notes:
%   See davidakenny.net/cm/mediate.htm: discussion on use of significance 
%   vs. nonzero coefficients in these models, and other relevant concepts
%   Requires same dv and med vars (unless pad cols with empty) across all models, 
%   and paired matching iv
%   Assumes same iv across all med within dv for table output formatting
%
%   OUTPUT: 
%   t_struct: 1 table of t values from Sobel test for each dependent variable 
%   t_struct_sig: same table, subset by significance
%   (rows = independent variables, columns = mediator variables)
%   t_struct_med: 1 = complete mediator, 0 = partial mediator, else=NaN
%
%   DESCRIPTION:
%   X = independent variables
%   M = mediator variables
%   Y = dependent variables
%   Models1: X-->Y
%   Models2: X-->M
%   Models3: X+M-->Y
%
%   t = numerator / SE_pooled 
%
%   Numerator method options: 
%       1 = a*B (product of coefficients)
%       2 = (T-T')
%   a = unstandardized coefficient of X in model2
%   B = unstandardized coefficient of M in model3
%   T = unstandardized coefficient of X in model1
%   T' = unstandardized coefficient of X in model3
%
%   methods 1 and 2 are equivalent only with equivalent samples used in
%   both models (method 1 is more common)
%   
%   SE_pooled = sqrt(a^2*SE_B^2 + B^2*SE_a^2)
%   
%   t = zscore (on normal distribution), so if abs(t) > 1.96, then p<0.05,
%   so there is a significant mediation effect
%
%   results for t_struct (and therefore t_struct_sig) are subset by whether 
%   all involved coefficients are significant:
%   X in models1 and models2, M in models3
%   
%   results in t_struct_med show a 1 for results in t_struct_sig where
%   coefficients of X in models3 are non significant (full mediation), 
%   and 0 where coefficients of X in models3 are significant and different
%   from coefficients of X in models1 (partial mediation)

%get numerator method str:
if num_method ==1
    num_method_str = 'a*B';
elseif num_method==2
    num_method_str = 'T-Tprime';
end

% Create map of variable names to file name extensions
extMap = containers.Map(adjustment_vars, adjustment_var_labels);

iv_list = adjustment_vars';

for c = 1:numel(cohorts)

    cohort = cohorts{c};
    models1 = load(fullfile(path_to_results, [pathA_models cohort '.mat'])).models;
    models2_base = [pathB_models cohort];
    models3_base = [pathD_models cohort];
    
    for i = 1:numel(iv_list)
    
        %setup storage:
        t_struct = struct;
        t_struct_sig = struct;
        t_struct_med = struct;
        t_struct_diff = struct;
    
        models3 = load(fullfile(path_to_results, [models3_base '_' extMap(iv_list{i}) '.mat'])).models;
    
        for cv_idx = 1:7
            % disp(['MENTAL HEALTH: ' iv_list{i} '    SURVEY: ' num2str(cv_idx)])
            models2 = load(fullfile(path_to_results, [models2_base '_cv' num2str(cv_idx) '.mat'])).models;
            
            %get dependent variable names for table labels:
            dv_list = fieldnames(models1.main_stats);
            dv_list = dv_list(contains(dv_list, ['cv' num2str(cv_idx)]));
            
            %get mediator variable names:
            net_list = fieldnames(models2.prop_stats.(iv_list{1}));
            med_list = models2.prop_stats.(iv_list{1}).(net_list{1}).Properties.RowNames;
            
            for d = 1:length(dv_list) %for each dependent var
        
                dv_var = dv_list{d};
                dv_reduced = regexprep(dv_var, '_cv\d+_[a-zA-Z]$', '');

                if contains(dv_var, 'affect')
                    dv_reduced = regexprep(dv_var, '_cv[1-7]', '');
                end
        
                for n = 1:numel(net_list)
    
                    %setup internal table storage for this dv
                    t_tbl = array2table(NaN(1, length(med_list)), 'RowNames', ...
                        iv_list(i), 'VariableNames', med_list);
                    t_sig = array2table(NaN(1, length(med_list)), 'RowNames', ...
                        iv_list(i), 'VariableNames', med_list);
                    t_med = array2table(NaN(1, length(med_list)), 'RowNames', ...
                        iv_list(i), 'VariableNames', med_list);
                    t_diff = array2table(NaN(1, length(med_list)), 'RowNames', ...
                        iv_list(i), 'VariableNames', med_list);
    
                    for m = 1:numel(med_list)
        
                        % disp(['SURVEY: ' num2str(cv_idx) '    RESPONSE: ' dv_reduced '    MEDIATOR: ' med_list{m} '    NETWORK: ' net_list{n}])
    
                        %check whether M is significant in X+M-->Y
                        sig_B_qvalue = models3.prop_stats.(['survey_' num2str(cv_idx)]).(dv_reduced).(net_list{n}).qvalue(med_list{m}) <= 0.05;
                        sig_B_model = models3.prop_stats.(['survey_' num2str(cv_idx)]).(dv_reduced).(net_list{n}).model_pvalue(med_list{m}) <= 0.05;
                        sig_B_intercept = models3.prop_stats.(['survey_' num2str(cv_idx)]).(dv_reduced).(net_list{n}).Intercept_pvalue(med_list{m}) <= 0.05;
                        sig_B = sig_B_qvalue && sig_B_model && sig_B_intercept;
    
                        if ~isnan(sig_B) && sig_B
    
                            %get a, B, T, Tprime
                            a.Estimate = models2.prop_stats.(iv_list{i}).(net_list{n}).regression_coef(med_list{m});
                            a.SE = models2.prop_stats.(iv_list{i}).(net_list{n}).SE(med_list{m});
                            B.Estimate = models3.prop_stats.(['survey_' num2str(cv_idx)]).(dv_reduced).(net_list{n}).regression_coef(med_list{m});
                            B.SE = models3.prop_stats.(['survey_' num2str(cv_idx)]).(dv_reduced).(net_list{n}).SE(med_list{m});
                            T.Estimate = models1.main_stats.(dv_var).(iv_list{i}).regression_coef(dv_var);
                            Tprime.Estimate = models3.all_stats.(['survey_' num2str(cv_idx)]).(dv_reduced).(net_list{n}).(med_list{m}).regression_coef(iv_list{i});
    
                            %calculate selected statistic and insert into table
                            denominators = sqrt(a.Estimate.^2*B.SE^2 + B.Estimate^2*a.SE.^2);
    
                            if num_method==1
                                numerators = a.Estimate * B.Estimate;
    
                            elseif num_method==2
                                numerators = T.Estimate - Tprime.Estimate;
                            end
    
                            t_tbl{1,m} = numerators./denominators;
    
                            %subset by which coefficients are significant across the
                            %models:
                            sig_a_qvalue = models2.prop_stats.(iv_list{i}).(net_list{n}).qvalue(med_list{m}) <= 0.05;
                            sig_a_model = models2.prop_stats.(iv_list{i}).(net_list{n}).model_pvalue(med_list{m}) <= 0.05;
                            sig_a_intercept = models2.prop_stats.(iv_list{i}).(net_list{n}).Intercept_pvalue(med_list{m}) <= 0.05;
                            sig_a = sig_a_qvalue && sig_a_model && sig_a_intercept;
    
                            if isnan(models1.main_stats.(dv_var).(iv_list{i}).pvalue(dv_var))
                                continue
                            end
                                
                            sig_T_qvalue = models1.main_stats.(dv_var).(iv_list{i}).qvalue(dv_var) <= 0.05;
                            sig_T_model = models1.main_stats.(dv_var).(iv_list{i}).model_pvalue(dv_var) <= 0.05;
                            sig_T_intercept = models1.main_stats.(dv_var).(iv_list{i}).Intercept_pvalue(dv_var) <= 0.05;
                            sig_T = sig_T_qvalue && sig_T_model && sig_T_intercept;
    
                            sig_all = sig_a & sig_T;
    
                            if ~sig_all
                                t_tbl{1,m} = NaN; %remove values from non significant
                            end
    
                            %subset by significant t statistic as z score:
                            t_sig_vals = abs(t_tbl{1,m})>=1.96; %p<0.05
                            t_sig{1,m} = t_tbl{1,m};
    
                            %assess partial or complete moderation:
                            sig_Tprime = models3.all_stats.(['survey_' num2str(cv_idx)]).(dv_reduced).(net_list{n}).(med_list{m}).qvalue(iv_list{i}) <= 0.05;
                            %where all others are significant and t statistic is
                            %significant, but models3 X is not significant:
                            full_med = ~sig_Tprime & t_sig_vals;
                            if full_med
                                t_med{1,m} = 1;
                            end
                            %where all, inclding models3 X are significant, but
                            %values are different for X from models1 to models3
                            partial_med = sig_Tprime & t_sig_vals & (T.Estimate ~= Tprime.Estimate);
                            if partial_med
                                t_med{1,m} = 0;
                            end

                            if sig_T && sig_Tprime
                                t_diff{1,m} = Tprime.Estimate / T.Estimate;
                            end
    
                            %else, cannot have mediation effect where sig_B is false
                        end
                    end
    
                    %put into main struct
                    t_struct.(iv_list{i}).(['survey_' num2str(cv_idx)]).(dv_list{d}).(net_list{n}) = t_tbl;
                    t_struct_sig.(iv_list{i}).(['survey_' num2str(cv_idx)]).(dv_list{d}).(net_list{n}) = t_sig;
                    t_struct_med.(iv_list{i}).(['survey_' num2str(cv_idx)]).(dv_list{d}).(net_list{n}) = t_med;
                    t_struct_diff.(iv_list{i}).(['survey_' num2str(cv_idx)]).(dv_list{d}).(net_list{n}) = t_diff;
    
                end
            end %else no models1 for this dv, so no calculations
        end
        save(fullfile(saveDir, ['sobel_test_results_' extMap(iv_list{i}) '_cohort' cohort '.mat']), 't_struct', 't_struct_sig', 't_struct_med', 't_struct_diff');
    end
    
    % Create spreadsheet of results
    output_tbl = table([], [], [], [], [], [], [], ...
        'VariableNames',{'Survey','IndependentVariable','DependentVariable','Network','Property','TValue','Mediation'});
    
    for i = 1:numel(keys)
    
        premh = keys{i};
        results = load(['results/sobel_tests/struc_sobel_test_results_' extMap(premh) '_cohort' cohort '_CENTERED.mat']);
    
        for cv_idx = 1:7
            dv = fieldnames(results.t_struct.(premh).(['survey_' num2str(cv_idx)]));
            for d = 1:numel(dv)
                networks = fieldnames(results.t_struct.(premh).(['survey_' num2str(cv_idx)]).(dv{d}));
    
                for n = 1:numel(networks)
                    tbl = results.t_struct.(premh).(['survey_' num2str(cv_idx)]).(dv{d}).(networks{n});
                    tbl_med = results.t_struct_med.(premh).(['survey_' num2str(cv_idx)]).(dv{d}).(networks{n});
                    tbl_sig = results.t_struct_sig.(premh).(['survey_' num2str(cv_idx)]).(dv{d}).(networks{n});
                    tbl_diff = results.t_struct_diff.(premh).(['survey_' num2str(cv_idx)]).(dv{d}).(networks{n});
    
                    if ~all(isnan(table2array(tbl_med)), 'all') && ~contains(networks{n}, 'Vis')
                        % tbl_diff
                        disp(['SURVEY: ' num2str(cv_idx) '    PREMH: ' keys{i} '    OUTCOME: ' dv{d} '    NETWORK: ' networks{n}])
    
                        tbl_array = table2array(tbl_med);
                        disp('T_STRUCT_MED')
                        disp(tbl_med(any(~isnan(tbl_array), 2), any(~isnan(tbl_array), 1)))
                        
                        % For tbl_med, filter rows and cols with non-NaN values:
                        med_array = table2array(tbl_med);
                        rows_to_keep = any(~isnan(med_array), 2);
                        cols_to_keep = any(~isnan(med_array), 1);
                        filtered_tbl_med = tbl_med(rows_to_keep, cols_to_keep);
                        
                        % Property: column names of the filtered tbl_med
                        property_str = strjoin(filtered_tbl_med.Properties.VariableNames, ', ');
                        
                        % For tbl_sig, filter using the same column filter as tbl_med.
                        sig_array = table2array(tbl_sig);
    
                        rows_to_keep_sig = any(~isnan(sig_array), 2);
                        filtered_tbl_sig = tbl_sig(rows_to_keep_sig, cols_to_keep);
                        if height(filtered_tbl_sig) >= 1
                            t_values = filtered_tbl_sig{1, :};
                            % Convert numeric t-values to string and join with commas.
                            t_value_str = strjoin(arrayfun(@(x) num2str(x), t_values, 'UniformOutput', false), ', ');
                        else
                            t_value_str = '';
                        end
                        
                        % Mediation: all values from the filtered tbl_med as a comma-separated list.
                        med_values = table2array(filtered_tbl_med);
                        % Convert all numbers to strings. Flatten row-wise.
                        med_cell = arrayfun(@(x) num2str(x), med_values, 'UniformOutput', false);
                        med_cell = strrep(med_cell, '0', 'Partial');
                        med_cell = strrep(med_cell, '1', 'Full');
                        mediation_str = strjoin(med_cell(:)', ', ');
    
                        diff_array = table2array(tbl_diff);
                        rows_to_keep_diff = any(~isnan(diff_array), 2);
                        cols_to_keep_diff = any(~isnan(diff_array), 1);
                        filtered_tbl_diff = tbl_diff(rows_to_keep_diff, cols_to_keep_diff);
                        if height(filtered_tbl_diff) > 0 && width(filtered_tbl_diff) > 0
                            diff_vals = table2array(filtered_tbl_diff);
                            diff_cell = arrayfun(@(x) num2str(x), diff_vals(:), 'UniformOutput', false);
                            diff_str = strjoin(diff_cell, ', ');
                        else
                            diff_str = '';
                        end
                        
                        % --- Add row to output_tbl --- %
                        new_row = {num2str(cv_idx), premh, dv{d}, networks{n}, property_str, t_value_str, mediation_str};
                        new_tbl = cell2table(new_row, 'VariableNames',{'Survey','IndependentVariable','DependentVariable','Network','Property','TValue','Mediation'});
                        output_tbl = [output_tbl; new_tbl];
                    end
                end
            end
        end
    end
        
    writetable(output_tbl, fullfile(saveDir, ['sobel_test_results_tabulated_cohort' cohort '.xlsx']), 'Sheet', ['Cohort' cohort]);
end

end



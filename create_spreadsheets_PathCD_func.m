function create_spreadsheets_PathCD_func(path_to_data, outputfile_mat, outputfile_xlsx, lme, adjustments, adjustments_cleaned, brain_mh_interactions)

% PATH C
if isempty(adjustments)
    pathD = false;

    % Connectome
    find_significance_PathCD_func(path_to_data, [outputfile_mat '_connectome_cohortA.mat'], [outputfile_xlsx '_connectome_cohortA.xlsx'], 'connectome', lme, 'Cohort A', pathD);
    find_significance_PathCD_func(path_to_data, [outputfile_mat '_connectome_cohortB.mat'], [outputfile_xlsx '_connectome_cohortB.xlsx'], 'connectome', lme, 'Cohort B', pathD);
    
    % Network
    find_significance_PathCD_func(path_to_data, [outputfile_mat '_network_cohortA.mat'], [outputfile_xlsx '_network_cohortA.xlsx'], 'network', lme, 'Cohort A', pathD);
    find_significance_PathCD_func(path_to_data, [outputfile_mat '_network_cohortB.mat'], [outputfile_xlsx '_network_cohortB.xlsx'], 'network', lme, 'Cohort B', pathD);

    % Node
    find_significance_PathCD_func(path_to_data, [outputfile_mat '_node_cohortA.mat'], [outputfile_xlsx '_node_cohortA.xlsx'], 'node', lme, 'Cohort A', pathD);
    find_significance_PathCD_func(path_to_data, [outputfile_mat '_node_cohortB.mat'], [outputfile_xlsx '_node_cohortB.xlsx'], 'node', lme, 'Cohort B', pathD);

% PATH D
else
    level_of_analysis = {'connectome', 'network', 'node'};
    level_of_analysis_up = {'Connec', 'Network', 'Node'};
    pathD = true;

    for i = 1:numel(level_of_analysis)
        for adj_idx = 1:numel(adjustments)
            if ~strcmp(level_of_analysis{i}, 'node')
                mediation_table = create_mediation_table([outputfile_mat '_' level_of_analysis{i} '_cohortA_' adjustments_cleaned{adj_idx} '.mat'], brain_mh_interactions);
                tabname = [level_of_analysis_up{i} ' - Cohort A - ' strcat(upper(adjustments_cleaned{adj_idx}(1)), lower(adjustments_cleaned{adj_idx}(2:end)))];
                if length(tabname) > 31
                    tabname = tabname(1:31);
                end
                writetable(mediation_table, [outputfile_xlsx '_' level_of_analysis{i} '.xlsx'], 'Sheet', tabname);

                mediation_table = create_mediation_table([outputfile_mat '_' level_of_analysis{i} '_cohortB_' adjustments_cleaned{adj_idx} '.mat'], brain_mh_interactions);
                tabname = [level_of_analysis_up{i} ' - Cohort B - ' strcat(upper(adjustments_cleaned{adj_idx}(1)), lower(adjustments_cleaned{adj_idx}(2:end)))];
                if length(tabname) > 31
                    tabname = tabname(1:31);
                end
                writetable(mediation_table, [outputfile_xlsx '_' level_of_analysis{i} '.xlsx'], 'Sheet', tabname);
            else
                tabname = [level_of_analysis_up{i} ' - Cohort A - ' strcat(upper(adjustments_cleaned{adj_idx}(1)), lower(adjustments_cleaned{adj_idx}(2:end)))];
                if length(tabname) > 31
                    tabname = tabname(1:31);
                end
                find_significance_PathCD_func(path_to_data, [outputfile_mat '_node_cohortA_' adjustments_cleaned{adj_idx} '.mat'], [outputfile_xlsx '_node.xlsx'], tabname, lme, 'Cohort A', pathD);

                tabname = [level_of_analysis_up{i} ' - Cohort B - ' strcat(upper(adjustments_cleaned{adj_idx}(1)), lower(adjustments_cleaned{adj_idx}(2:end)))];
                if length(tabname) > 31
                    tabname = tabname(1:31);
                end
                find_significance_PathCD_func(path_to_data, [outputfile_mat '_node_cohortB_' adjustments_cleaned{adj_idx} '.mat'], [outputfile_xlsx '_node.xlsx'], tabname, lme, 'Cohort B', pathD);
            end
        end
    end
end

end
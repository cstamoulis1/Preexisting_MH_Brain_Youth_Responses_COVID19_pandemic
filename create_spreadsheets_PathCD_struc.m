function create_spreadsheets_PathCD_struc(outputfile_mat, outputfile_xlsx, lme, adjustments, adjustments_cleaned, brain_mh_interactions)

% PATH C
if isempty(adjustments)
    find_significance_PathCD_struc([outputfile_mat '_cohortA.mat'], [outputfile_xlsx '_cohortA.xlsx'], lme, 'Cohort A');
    find_significance_PathCD_struc([outputfile_mat '_cohortB.mat'], [outputfile_xlsx '_cohortB.xlsx'], lme, 'Cohort B');

% PATH D
else
    for adj_idx = 1:numel(adjustments)
        try
            mediation_table = create_mediation_table([outputfile_mat '_cohortA_' adjustments_cleaned{adj_idx} '.mat'], brain_mh_interactions);
            tabname = ['Struc - Cohort A - ' strcat(upper(adjustments_cleaned{adj_idx}(1)), lower(adjustments_cleaned{adj_idx}(2:end)))];
            writetable(mediation_table, [outputfile_xlsx '.xlsx'], 'Sheet', tabname);
        catch ME
            disp(ME.message)
        end

        try
            mediation_table = create_mediation_table([outputfile_mat '_cohortB_' adjustments_cleaned{adj_idx} '.mat'], brain_mh_interactions);
            tabname = ['Struc - Cohort B - ' strcat(upper(adjustments_cleaned{adj_idx}(1)), lower(adjustments_cleaned{adj_idx}(2:end)))];
            writetable(mediation_table, [outputfile_xlsx '.xlsx'], 'Sheet', tabname);
        catch ME
            disp(ME.message)
        end
    end
end

end
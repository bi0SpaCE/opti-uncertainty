function results = run_optimization(configFile)
%RUN_OPTIMIZATION Search candidates using an existing fitted model.
% R = run_optimization;             % default July paperboard search
% R = run_optimization(configFile); % any supported configured case
% Use generate_case_study_figures(configFile,R) for the paperboard report.
root=fileparts(fileparts(mfilename('fullpath')));addpath(root);paths=setup_optuncert;
if nargin<1 || isempty(configFile),configFile=paths.config;end
results=optimize_surrogate(configFile);
for k=1:numel(results.groups)
    a=results.groups{k};fprintf('Scenario %g: %s\n',a.group,a.status);
    disp(a.selected_table);
end
fprintf('Saved optimization: %s\n',results.output_directory);
end

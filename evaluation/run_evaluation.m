function result = run_evaluation(operation,configFile)
%RUN_EVALUATION Reuse a fitted model without training or decision search.
% A = run_evaluation;                 % uncertain-input propagation at a design
% P = run_evaluation('conditional');  % GP distributions at complete input rows
% M = run_evaluation('plots');        % conditional GP slices and shaded bands
% A = run_evaluation('assess',configFile); % alternative configured case
root=fileparts(fileparts(mfilename('fullpath')));addpath(root);paths=setup_optuncert;
if nargin<1 || isempty(operation),operation='assess';end
if nargin<2 || isempty(configFile),configFile=paths.config;end
cfg=validate_configuration(configFile);
switch operation
    case 'assess'
        result=assess_design(cfg);
        fprintf('Fixed-design assessment, scenario %g. No decision search.\n',result.group);
        disp(result.table);
    case 'conditional'
        result=evaluate_surrogate(cfg);
        fprintf('Conditional GP prediction, scenario %g. Physical uncertain inputs are fixed at each query row.\n',result.group);
        for k=1:size(result.X,1)
            fprintf('Query row %d\n',k);
            disp(table(string(result.response_names(:)),string(result.units(:)), ...
                result.central(k,:)',result.mean(k,:)',result.sd(k,:)', ...
                result.lower(k,:)',result.upper(k,:)', ...
                'VariableNames',{'Response','Unit','Central','Mean','StdDev','Lower','Upper'}));
        end
    case 'plots'
        [result,~]=plot_kriging_uncertainty(configFile);
        return
    otherwise
        error('Use assess, conditional or plots.');
end
if isfield(cfg.files,'evaluation_results')
    parent=ouinternal.ou_path(cfg.root,cfg.files.evaluation_results);
else
    parent=fullfile(ouinternal.ou_path(cfg.root,cfg.files.results),'evaluation');
end
if ~isfolder(parent),mkdir(parent);end
[~,token]=fileparts(tempname(parent));
folder=fullfile(parent,[datestr(now,'yyyymmdd_HHMMSS') '_' operation '_' token]);mkdir(folder);
result.output_directory=folder;config=rmfield(cfg,'root'); %#ok<NASGU>
save(fullfile(folder,'evaluation_results.mat'),'result','config','-v7.3');
if strcmp(operation,'assess'),writetable(result.table,fullfile(folder,'assessment.csv'));end
fid=fopen(fullfile(folder,'configuration_used.json'),'w','n','UTF-8');assert(fid>=0,'Cannot write configuration snapshot.');
cleanup=onCleanup(@() fclose(fid));fprintf(fid,'%s\n',jsonencode(config,'PrettyPrint',true)); %#ok<NASGU>
fprintf('Saved evaluation: %s\n',folder);
end

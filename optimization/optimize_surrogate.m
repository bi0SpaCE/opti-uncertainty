function results = optimize_surrogate(configFile, surrogate)
%OPTIMIZE_SURROGATE Configurable finite-candidate reliability optimization.
% Any positive number of numeric decisions, objective quantities and Pareto
% axes; zero or more physical uncertain inputs and separate constraints.
% This is grid/LHS search, not a certificate of a continuous global optimum.
cfg=ouinternal.ou_config(configFile);ouinternal.ou_validate(cfg);
if nargin<2 || isempty(surrogate)
    saved=load(ouinternal.ou_path(cfg.root,cfg.files.model),'surrogate');surrogate=saved.surrogate;
end
D=ouinternal.ou_candidates(cfg);results.config=rmfield(cfg,'root');
results.createdAt=datestr(now,'yyyy-mm-dd HH:MM:SS');results.modelCreatedAt=surrogate.createdAt;
results.matlabVersion=version;results.modelValidationStatus=surrogate.validationStatus;
results.candidate_method=cfg.optimization.search.method;results.candidate_count=size(D,1);
results.groups=cell(numel(cfg.optimization.groups),1);
for k=1:numel(results.groups)
    g=cfg.optimization.groups(k);fprintf('Scenario %g: assessing %d candidates.\n',g,size(D,1));
    results.groups{k}=ouinternal.ou_assess(cfg,g,D,surrogate,@evaluate_surrogate);
    fprintf('  %s\n',results.groups{k}.status);
end
parent=ouinternal.ou_path(cfg.root,cfg.files.results);if ~isfolder(parent),mkdir(parent);end
[~,token]=fileparts(tempname(parent));folder=fullfile(parent,[datestr(now,'yyyymmdd_HHMMSS') '_' token]);mkdir(folder);
results.output_directory=folder;
save(fullfile(folder,'optimization_results.mat'),'results','-v7.3');
fid=fopen(fullfile(folder,'configuration_used.json'),'w','n','UTF-8');assert(fid>=0,'Cannot write configuration snapshot.');
cleanup=onCleanup(@() fclose(fid));fprintf(fid,'%s\n',jsonencode(results.config,'PrettyPrint',true));clear cleanup
for k=1:numel(results.groups)
    a=results.groups{k};stem=sprintf('group_%g',a.group);
    writetable(a.table,fullfile(folder,[stem '_all_candidates.csv']));
    writetable(a.pareto_table,fullfile(folder,[stem '_pareto.csv']));
    writetable(a.selected_table,fullfile(folder,[stem '_selected.csv']));
end
if cfg.plots.enabled,plot_optimization_results(cfg,results);end
fprintf('Saved results: %s\n',folder);
end

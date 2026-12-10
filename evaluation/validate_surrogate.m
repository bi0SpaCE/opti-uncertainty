function metrics = validate_surrogate(configFile,validationFile,outputFile)
%VALIDATE_SURROGATE Independent prediction checks on a user-supplied CSV.
% Rejects scenario/input rows already present in the stored training dataset.
cfg=validate_configuration(configFile);
saved=load(ouinternal.ou_path(cfg.root,cfg.files.model),'surrogate','trainingData');
assert(isfield(saved,'trainingData'),'The model must include its training table.');
T=readtable(validationFile);inputs={cfg.inputs.name};outputs={cfg.outputs.name};
groupName=cfg.data.group_column;columns=[{groupName} inputs outputs];
assert(all(ismember(columns,T.Properties.VariableNames)),'Validation CSV is missing configured columns.');
X=T{:,inputs};Y=T{:,outputs};groups=T{:,groupName};
assert(~isempty(X) && isnumeric(X) && isnumeric(Y) && isnumeric(groups),'Validation values must be nonempty and numeric.');
assert(all(isfinite(X(:))) && all(isfinite(Y(:))) && all(isfinite(groups)),'Validation values must be finite.');
assert(all(ismember(groups,cfg.groups.values)),'Unknown validation scenario.');
coordinates=[{groupName} inputs];
assert(~any(ismember(T{:,coordinates},saved.trainingData{:,coordinates},'rows')), ...
    'Validation contains training scenario/input combinations; supply independent evaluations.');
rows={};
for group=unique(groups(:))'
    ix=groups==group;p=evaluate_surrogate(cfg,group,X(ix,:),saved.surrogate);
    for j=1:numel(outputs)
        truth=Y(ix,j);error=p.central(:,j)-truth;
        rows(end+1,:)={group,outputs{j},cfg.outputs(j).unit,sum(ix), ...
            sqrt(mean(error.^2)),mean(error),max(abs(error)), ...
            mean(truth>=p.lower(:,j) & truth<=p.upper(:,j)),p.coverage,p.uncertainty_type}; %#ok<AGROW>
    end
end
metrics=cell2table(rows,'VariableNames',{'Group','Response','Unit','ValidationRows', ...
    'CentralRMSE','CentralMeanError','CentralMaxAbsError','IntervalCoverage','NominalCoverage','UncertaintyType'});
if nargin>=3 && ~isempty(outputFile)
    folder=fileparts(outputFile);if ~isempty(folder) && ~isfolder(folder),mkdir(folder);end
    writetable(metrics,outputFile);
end
disp(metrics);
end

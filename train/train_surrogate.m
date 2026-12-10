function [surrogate, report] = train_surrogate(configFile)
%TRAIN_SURROGATE Stage 1. Fit independent GP responses for each scenario group.
%   [surrogate, report] = train_surrogate('config.json')
% All case-specific inputs, response names, transforms, domains and numerical
% settings come from the JSON. This function never runs Aspen or optimization.
% Requires MATLAB R2021a+ and Statistics and Machine Learning Toolbox.
% See README.md for the data contract and verification procedure.

cfg = ouinternal.ou_config(configFile);
assert(exist('fitrgp','file') ~= 0, 'Statistics and Machine Learning Toolbox is required.');
inputNames = {cfg.inputs.name}; outputNames = {cfg.outputs.name};
lower = [cfg.inputs.lower]; upper = [cfg.inputs.upper];
assert(all(isfinite([lower upper])) && all(upper > lower), 'Invalid input bounds.');
assert(numel(unique(inputNames)) == numel(inputNames), 'Duplicate input names.');
assert(numel(unique(outputNames)) == numel(outputNames), 'Duplicate output names.');
assert(all(ismember({cfg.outputs.transform},{'identity','natural_log'})), 'Unsupported transform.');
assert(numel(cfg.groups.values) == numel(cfg.groups.labels), 'Group labels/values mismatch.');
assert(numel(unique(cfg.groups.values)) == numel(cfg.groups.values), 'Duplicate groups.');
assert(all(isfinite(cfg.groups.values)), 'Group values must be finite numbers.');
g = cfg.training;
assert(strcmp(g.fit_method,'exact') && strcmp(g.predict_method,'exact'), ...
    'This implementation requires exact GP fitting and prediction.');
assert(~g.standardize, 'Inputs already use JSON domain scaling; standardize must be false.');
validateattributes(g.sigma_initial,{'numeric'},{'scalar','finite','positive'});
validateattributes(g.sigma_floor,{'numeric'},{'scalar','finite','positive','<',g.sigma_initial});
validateattributes(g.constant_relative_tolerance,{'numeric'},{'scalar','finite','positive'});
assert(all(isfinite(g.initial_kernel_parameters)) && all(g.initial_kernel_parameters > 0), ...
    'Initial kernel parameters must be positive finite values.');

filename = resolvePath(cfg.root,cfg.data.file);
assert(isfile(filename),'Training dataset not found: %s',filename);
opts = detectImportOptions(filename);
textColumns = intersect(cellstr(string(cfg.data.text_columns)),opts.VariableNames);
if ~isempty(textColumns), opts = setvartype(opts,textColumns,'string'); end
T = readtable(filename,opts);
required = [inputNames outputNames {cfg.data.group_column cfg.data.row_id_column}];
assert(all(ismember(required,T.Properties.VariableNames)), 'Required columns are missing from the dataset.');
X = T{:,inputNames}; Y = T{:,outputNames}; groups = T{:,cfg.data.group_column};
assert(isnumeric(X) && isnumeric(Y) && isnumeric(groups), 'Input/output/group columns must be numeric.');
assert(all(isfinite(X(:))) && all(isfinite(Y(:))) && all(isfinite(groups)), 'Nonfinite training data.');
if cfg.data.expected_rows > 0
    assert(height(T) == cfg.data.expected_rows, 'Unexpected row count; update JSON if the dataset changed.');
end
assert(numel(unique(T{:,cfg.data.row_id_column})) == height(T), 'Row IDs must be unique.');
assert(size(unique([groups X],'rows'),1) == height(T), 'Duplicate group/input combinations.');
assert(isequal(sort(unique(groups(:))),sort(cfg.groups.values(:))), 'Dataset and configured groups differ.');
tol = cfg.prediction.domain_tolerance;
assert(all(all(X >= lower-tol & X <= upper+tol)), 'Training inputs exceed the configured domain.');
oldRng = rng; restoreRng = onCleanup(@() rng(oldRng)); %#ok<NASGU>
rng(g.seed,g.rng_algorithm);

surrogate.schemaVersion = cfg.schema_version;
surrogate.inputNames = inputNames; surrogate.responses = outputNames;
surrogate.responseUnits = {cfg.outputs.unit};
surrogate.lb = lower; surrogate.ub = upper;
surrogate.groupValues = cfg.groups.values(:)';
surrogate.groupLabels = cfg.groups.labels;
surrogate.trainingRows = T{:,cfg.data.row_id_column};
surrogate.trainingDefinition = struct('inputs',cfg.inputs,'outputs',cfg.outputs,'training',g);
surrogate.configurationAtTraining = rmfield(cfg,'root');
surrogate.createdAt = datestr(now,'yyyy-mm-dd HH:MM:SS');
surrogate.matlabVersion = version;
surrogate.validationStatus = 'training_residuals_only; not independent predictive validation';
surrogate.models = cell(numel(cfg.groups.values),numel(outputNames));
metrics = cell(size(surrogate.models)); timer = tic;
for k = 1:numel(cfg.groups.values)
    rows = groups == cfg.groups.values(k); Xi = X(rows,:);
    if cfg.data.expected_rows_per_group > 0
        assert(sum(rows) == cfg.data.expected_rows_per_group, 'Unexpected rows in group %g.',cfg.groups.values(k));
    end
    assert(all(max(Xi,[],1)>min(Xi,[],1)), 'Every fitted input needs variation in each group.');
    if strcmp(g.basis,'linear')
        assert(rank([ones(size(Xi,1),1) (Xi-lower)./(upper-lower)])==size(Xi,2)+1, ...
            'The linear trend is rank deficient; improve the training design or choose constant basis.');
    end
    assert(size(Xi,1) > size(Xi,2), 'Too few data points in this group.');
    for j = 1:numel(outputNames)
        model = fitOne(Xi,Y(rows,j),cfg.outputs(j),cfg);
        surrogate.models{k,j} = model;
        if model.constant
            fit = repmat(model.center,sum(rows),1);
        else
            fit = model.center + model.scale*predict(model.gp,(Xi-lower)./(upper-lower));
        end
        if model.isLog, fit = exp(fit); end
        residual = fit-Y(rows,j);
        metrics{k,j} = {cfg.groups.values(k),outputNames{j},sum(rows), ...
            sqrt(mean(residual.^2)),max(abs(residual)),model.constant};
        fprintf('Group %g | %s\n',cfg.groups.values(k),outputNames{j});
    end
end
surrogate.trainingSeconds = toc(timer);
report = cell2table(vertcat(metrics{:}), 'VariableNames', ...
    {'group','response','training_rows','training_RMSE','training_max_abs_error','constant_response'});

% Check exact persistence before publishing the trained MAT artifact.
modelFile = resolvePath(cfg.root,cfg.files.model);
folder = fileparts(modelFile); if ~isfolder(folder), mkdir(folder); end
trainingData = T; config = rmfield(cfg,'root'); %#ok<NASGU>
temporary = [tempname(folder) '.mat'];
cleanup = onCleanup(@() removeTemporary(temporary)); %#ok<NASGU>
save(temporary,'surrogate','trainingData','config','report','-v7.3');
loaded = load(temporary,'surrogate');
for k = 1:numel(cfg.groups.values)
    q = X(groups == cfg.groups.values(k),:);
    a = evaluate_surrogate(cfg,cfg.groups.values(k),q,surrogate);
    b = evaluate_surrogate(cfg,cfg.groups.values(k),q,loaded.surrogate);
    comparePredictions(a,b,cfg.verification.relative_tolerance);
end

% Optional prediction comparison against a saved reference model.
reference = ''; % Legacy model comparison is available through compare_with_legacy.m.
if ~isempty(reference)
    ref = load(resolvePath(cfg.root,reference),'surrogate');
    for k = 1:numel(cfg.groups.values)
        q = [X(groups == cfg.groups.values(k),:); cfg.prediction.query.points];
        a = evaluate_surrogate(cfg,cfg.groups.values(k),q,surrogate);
        b = evaluate_surrogate(cfg,cfg.groups.values(k),q,ref.surrogate);
        comparePredictions(a,b,cfg.verification.relative_tolerance);
    end
end
[ok,message] = movefile(temporary,modelFile,'f'); assert(ok,'%s',message);
writetable(report,fullfile(folder,'training_diagnostics.csv'));
fprintf('Saved %s. Training residuals are not independent validation.\n',modelFile);
end

function model = fitOne(X,y,output,cfg)
g = cfg.training;
model.isLog = strcmp(output.transform,'natural_log');
if model.isLog
    assert(all(y > 0),'Log-transformed response %s must be strictly positive.',output.name);
    y = log(y);
end
model.center = mean(y); model.scale = std(y,0);
model.constant = model.scale < g.constant_relative_tolerance*max(1,abs(model.center));
model.lb = [cfg.inputs.lower]; model.ub = [cfg.inputs.upper];
if model.constant, model.scale = 1; model.gp = []; return; end
Xs = (X-model.lb)./(model.ub-model.lb); z = (y-model.center)/model.scale;
model.gp = fitrgp(Xs,z,'BasisFunction',g.basis,'KernelFunction',g.kernel, ...
    'KernelParameters',ouinternal.ou_kernel_parameters(g,size(X,2)),'Standardize',g.standardize, ...
    'FitMethod',g.fit_method,'PredictMethod',g.predict_method, ...
    'Sigma',g.sigma_initial,'SigmaLowerBound',g.sigma_floor, ...
    'ConstantSigma',g.constant_sigma,'Optimizer',g.optimizer);
end

function comparePredictions(a,b,tolerance)
fields = {'central','sd_transformed'};
for k = 1:numel(fields)
    x = a.(fields{k}); y = b.(fields{k});
    e = abs(x-y)./max(1,abs(y));
    assert(all(e(:) <= tolerance), 'Prediction parity failed for %s (maximum scaled error %g).',fields{k},max(e(:)));
end
end
function p = resolvePath(root,p)
if ~(startsWith(p,filesep) || ~isempty(regexp(p,'^[A-Za-z]:[\\/]','once'))), p = fullfile(root,p); end
end
function removeTemporary(p)
if isfile(p), delete(p); end
end

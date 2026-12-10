function result = evaluate_surrogate(configFile, group, X, surrogate, responseNames, computeUncertainty)
%EVALUATE_SURROGATE Stage 2. Return pointwise predictive distributions.
%   P = evaluate_surrogate('config.json')                 % JSON query
%   P = evaluate_surrogate('config.json',group,X)         % explicit query
%   P = evaluate_surrogate(cfg,group,X,surrogate,names)    % in-memory use
%   P.central : central point estimate (median for log responses)
%   P.mean, P.sd, P.lower, P.upper : original response units
%   P.location_transformed, P.sd_transformed : Gaussian fitting space
% No sampling, fitting, plotting, or printing. Returning a distribution rather
% than one random draw makes uncertainty reproducible and reusable.
% Intervals are pointwise, conditional on estimated GP hyperparameters.
% computeUncertainty=false is a central-only performance path for stage 3.

cfg = ouinternal.ou_config(configFile);
if nargin < 2 || isempty(group), group = cfg.prediction.query.group; end
if nargin < 3 || isempty(X), X = cfg.prediction.query.points; end
if nargin < 4 || isempty(surrogate)
    s = load(resolvePath(cfg.root,cfg.files.model),'surrogate'); surrogate = s.surrogate;
end
if nargin < 5 || isempty(responseNames), responseNames = {cfg.outputs.name}; end
if nargin < 6, computeUncertainty = true; end
responseNames = cellstr(string(responseNames)); responseNames = responseNames(:)';
inputNames = {cfg.inputs.name}; names = {cfg.outputs.name};
assert(isequal(surrogate.inputNames(:),inputNames(:)), 'Model and JSON input order differ.');
assert(isequal(surrogate.responses(:),names(:)), 'Model and JSON output order differ.');
lower = [cfg.inputs.lower]; upper = [cfg.inputs.upper];
assert(isequal(surrogate.lb(:),lower(:)) && isequal(surrogate.ub(:),upper(:)), ...
    'JSON training domain differs from saved model. Retrain after changing input bounds.');
if isfield(surrogate,'trainingDefinition')
    d = surrogate.trainingDefinition;
    assert(isequaln(d.inputs,cfg.inputs) && isequaln(d.outputs,cfg.outputs) && ouinternal.ou_training_equal(d.training,cfg.training,numel(cfg.inputs)), ...
        'Training configuration differs from saved model. Restore it or retrain.');
end
if isfield(surrogate,'groupValues')
    values = surrogate.groupValues;
else
    % Compatibility with the original Paperboard producer MAT (month indexes are rows).
    values = 1:size(surrogate.models,1);
end
validateattributes(group,{'numeric'},{'scalar','real','finite'});
row = find(values == group); assert(isscalar(row),'Group is not available in the model.');
assert(ismember(group,cfg.groups.values),'Group is not enabled in the JSON.');
[found,index] = ismember(responseNames,names);
assert(all(found) && numel(unique(index)) == numel(index),'Unknown or duplicate response name.');
validateattributes(X,{'numeric'},{'2d','real','finite','nonempty'});
assert(size(X,2) == numel(inputNames),'X columns must follow JSON inputs order.');
assert(all(upper > lower),'Invalid calibrated domain.');
tol = cfg.prediction.domain_tolerance;
assert(all(all(X >= lower-tol & X <= upper+tol)),'Query outside calibrated domain; extrapolation is disabled.');
validateattributes(cfg.prediction.coverage,{'numeric'},{'scalar','finite','>',0,'<',1});
validateattributes(cfg.prediction.batch_rows,{'numeric'},{'scalar','integer','positive'});
validateattributes(cfg.prediction.negative_variance_tolerance,{'numeric'},{'scalar','finite','nonnegative'});
kind = validatestring(cfg.prediction.uncertainty_type,{'latent','response'});
quantile = sqrt(2)*erfinv(cfg.prediction.coverage);
N = size(X,1); J = numel(index); location = zeros(N,J);
if computeUncertainty, deviation = zeros(N,J); else, deviation = []; end
isLog = false(1,J);
varianceDiagnostics = repmat(struct('direct_recomputations',0,'roundoff_clips',0),1,J);
for j = 1:J
    m = surrogate.models{row,index(j)};
    isLog(j) = strcmp(cfg.outputs(index(j)).transform,'natural_log');
    assert(ismember(cfg.outputs(index(j)).transform,{'identity','natural_log'}),'Unsupported transform.');
    assert(m.isLog == isLog(j),'Saved response transform differs from JSON.');
    assert(isequal(m.lb(:),lower(:)) && isequal(m.ub(:),upper(:)),'Inconsistent model bounds.');
    if m.constant
        location(:,j) = m.center;
        continue
    end
    for first = 1:cfg.prediction.batch_rows:N
        ids = first:min(first+cfg.prediction.batch_rows-1,N);
        scaled = (X(ids,:)-lower)./(upper-lower);
        if computeUncertainty
            [mu,sd] = predict(m.gp,scaled);
            if strcmp(kind,'latent')
                [variance,diagnostic] = ouinternal.ou_latent_variance(m.gp,scaled,sd, ...
                    cfg.prediction.negative_variance_tolerance);
                varianceDiagnostics(j).direct_recomputations = ...
                    varianceDiagnostics(j).direct_recomputations+diagnostic.direct_recomputations;
                varianceDiagnostics(j).roundoff_clips = ...
                    varianceDiagnostics(j).roundoff_clips+diagnostic.roundoff_clips;
                sd = sqrt(variance);
            end
            deviation(ids,j) = m.scale*sd;
        else
            mu = predict(m.gp,scaled);
        end
        location(ids,j) = m.center+m.scale*mu;
    end
end
central = location; central(:,isLog) = exp(location(:,isLog));
result = struct('group',group,'X',X,'input_names',{inputNames}, ...
    'response_names',{responseNames},'units',{{cfg.outputs(index).unit}}, ...
    'central',central,'location_transformed',location,'sd_transformed',deviation, ...
    'uncertainty_type',kind,'coverage',cfg.prediction.coverage,'uncertainty_computed',logical(computeUncertainty));
assert(all(isfinite(central(:))),'Nonfinite central prediction.');
if ~computeUncertainty, return; end
variance = deviation.^2;
result.mean = location; result.sd = deviation;
result.lower = location-quantile*deviation;
result.upper = location+quantile*deviation;
result.mean(:,isLog) = exp(location(:,isLog)+variance(:,isLog)/2);
result.sd(:,isLog) = result.mean(:,isLog).*sqrt(expm1(variance(:,isLog)));
result.lower(:,isLog) = exp(result.lower(:,isLog));
result.upper(:,isLog) = exp(result.upper(:,isLog));
result.distribution = repmat({'normal'},1,J); result.distribution(isLog) = {'lognormal'};
result.distribution(cellfun(@(m) m.constant,surrogate.models(row,index))) = {'point_mass'};
result.variance_diagnostics = varianceDiagnostics;
result.interpretation = 'Pointwise conditional distributions; no cross-query or cross-output covariance supplied.';
checks = [result.mean result.sd result.lower result.upper deviation];
assert(all(isfinite(checks(:))),'Nonfinite uncertainty prediction; check fitted model.');
end

function p = resolvePath(root,p)
if ~(startsWith(p,filesep) || ~isempty(regexp(p,'^[A-Za-z]:[\\/]','once'))), p = fullfile(root,p); end
end

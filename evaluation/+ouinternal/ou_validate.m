function ou_validate(c)
% Semantic validation: unsupported mathematics fails explicitly.
assert(c.schema_version==2,'Use a schema_version 2 configuration. See migration guide.');
required(c,{'data','inputs','outputs','groups','training','prediction','optimization','assessment','files','verification'});
assert(~isempty(c.inputs) && ~isempty(c.outputs),'Inputs and outputs must be nonempty.');
names={c.inputs.name}; responses={c.outputs.name};
validNames(names); validNames(responses);
lo=[c.inputs.lower]; hi=[c.inputs.upper];
assert(all(isfinite([lo hi])) && all(hi>lo),'Every training domain must have finite lower < upper.');
assert(all(ismember({c.outputs.transform},{'identity','natural_log'})),'Unsupported response transformation.');
assert(all(isfinite(c.groups.values)) && ~isempty(c.groups.values) && ...
    numel(unique(c.groups.values))==numel(c.groups.values),'Invalid scenario values.');
assert(numel(c.groups.labels)==numel(c.groups.values),'Scenario labels do not match values.');
integer(c.data.expected_rows,0); integer(c.data.expected_rows_per_group,0);
assert(ismember(c.training.kernel,{'ardmatern52','ardmatern32','ardsquaredexponential','ardexponential'}), ...
    'Supported kernels: ardmatern52, ardmatern32, ardsquaredexponential, ardexponential.');
assert(ismember(c.training.basis,{'constant','linear','none'}),'Unsupported GP basis.');
assert(strcmp(c.training.fit_method,'exact') && strcmp(c.training.predict_method,'exact'), ...
    'This implementation uses exact GP fitting/prediction.');
assert(~c.training.standardize,'Input scaling is already performed using the configured domain.');
ouinternal.ou_kernel_parameters(c.training,numel(names));
positive(c.training.sigma_initial);positive(c.training.sigma_floor);
assert(c.training.sigma_floor<c.training.sigma_initial,'sigma_floor must be below sigma_initial.');
positive(c.training.constant_relative_tolerance);integer(c.training.seed,0);
assert(strcmp(c.training.rng_algorithm,'twister'),'Supported training RNG: twister.');
assert(ismember(c.prediction.uncertainty_type,{'latent','response'}),'Unknown GP uncertainty definition.');
prob(c.prediction.coverage); assert(c.prediction.coverage>0 && c.prediction.coverage<1,'Coverage must be in (0,1).');
integer(c.prediction.batch_rows,1);nonnegative(c.prediction.domain_tolerance);nonnegative(c.prediction.negative_variance_tolerance);
assert(ismember(c.prediction.query.group,c.groups.values),'Unknown query scenario.');
Q=c.prediction.query.points; assert(isnumeric(Q) && size(Q,2)==numel(names) && all(isfinite(Q(:))),'Invalid query dimensions.');
assert(all(all(Q>=lo & Q<=hi)),'Default query outside training domain.');
o=c.optimization;
required(o,{'decisions','uncertain_inputs','fixed_inputs','dependence','objectives','constraints','pareto_axes', ...
    'groups','reliability_mode','select_compromise','compromise_members','controller_tolerance','search','integration','designs_per_batch'});
assert(~isempty(o.decisions),'At least one decision variable is required.');
roles=[getNames(o.decisions,'input') getNames(o.uncertain_inputs,'input') getNames(o.fixed_inputs,'input')];
assert(numel(roles)==numel(names) && numel(unique(roles))==numel(names) && all(ismember(roles,names)), ...
    'Every fitted input must have exactly one role: decision, uncertain, or fixed.');
assert(~isempty(o.groups) && all(ismember(o.groups,c.groups.values)) && numel(unique(o.groups))==numel(o.groups),'Invalid optimization scenarios.');
for j=1:numel(o.decisions)
    x=o.decisions(j); idx=find(strcmp(names,x.input));
    assert(ismember(x.type,{'continuous','integer','discrete'}),'Decision type must be continuous, integer or numeric discrete.');
    if strcmp(x.type,'discrete')
        assert(isnumeric(x.values) && ~isempty(x.values) && all(isfinite(x.values)) && numel(unique(x.values))==numel(x.values),'Invalid admissible decision values.');
        support=[min(x.values) max(x.values)];
    else
        support=[x.lower x.upper];integer(x.points,2);
        if strcmp(x.type,'integer'), assert(all(support==fix(support)),'Integer decision bounds must be integers.'); end
    end
    assert(numel(support)==2 && all(isfinite(support)) && support(1)<=support(2) && support(1)>=lo(idx) && support(2)<=hi(idx),'Decision support exceeds fitted domain.');
end
for j=1:numel(o.fixed_inputs)
    x=o.fixed_inputs(j);idx=find(strcmp(names,x.input));
    assert(isscalar(x.value) && isfinite(x.value) && x.value>=lo(idx) && x.value<=hi(idx),'Invalid fixed input.');
end
assert(ismember(o.dependence.type,{'independent','empirical_joint'}),'Supported dependence: independent or empirical_joint.');
for j=1:numel(o.uncertain_inputs)
    x=o.uncertain_inputs(j);idx=find(strcmp(names,x.input));
    if strcmp(o.dependence.type,'empirical_joint')
        assert(strcmp(x.distribution,'empirical_joint'),'Use distribution empirical_joint for each jointly sampled input.');
        continue
    end
    assert(ismember(x.distribution,{'uniform','triangular','beta','truncated_normal','discrete'}),'Unsupported input distribution.');
    if strcmp(x.distribution,'discrete')
        v=x.values(:); w=x.probabilities(:);
        assert(~isempty(v) && numel(v)==numel(w) && all(isfinite(v)) && all(isfinite(w)) && all(w>=0) && abs(sum(w)-1)<=1e-12 && numel(unique(v))==numel(v),'Invalid discrete input mass function.');
        support=[min(v) max(v)];
    else
        support=[x.lower x.upper];assert(numel(support)==2 && all(isfinite(support)) && support(2)>support(1),'Invalid distribution support.');
        if strcmp(x.distribution,'triangular'), assert(isscalar(x.mode) && x.mode>=x.lower && x.mode<=x.upper,'Invalid triangular mode.'); end
        if strcmp(x.distribution,'beta'), positive(x.shape1);positive(x.shape2); end
        if strcmp(x.distribution,'truncated_normal'), positive(x.std);assert(isscalar(x.mean) && isfinite(x.mean),'Invalid normal location.'); end
    end
    assert(support(1)>=lo(idx) && support(2)<=hi(idx),'Uncertain support exceeds fitted domain. No implicit truncation is permitted.');
end
if strcmp(o.dependence.type,'empirical_joint')
    assert(~isempty(o.uncertain_inputs) && isfile(ouinternal.ou_path(c.root,o.dependence.joint_sample_file)),'Empirical joint sample CSV not found.');
end
assert(~isempty(o.objectives),'Define at least one objective.'); ids={o.objectives.id};validNames(ids);
for j=1:numel(o.objectives)
    x=o.objectives(j);
    assert(ismember(x.response,responses),'Objective references an unknown response.');
    assert(strcmp(x.statistic,'mean'),'Implemented objective statistic: mean. Add new statistics explicitly in code.');
    assert(ismember(x.prediction,{'central','posterior_mean'}),'Unknown objective prediction statistic.');
    assert(ismember(x.direction,{'minimize','maximize'}),'Unknown objective direction.');
    assert(isscalar(x.ideal) && isscalar(x.aspiration) && all(isfinite([x.ideal x.aspiration])),'Invalid preference levels.');
    if strcmp(x.direction,'minimize'), assert(x.aspiration>x.ideal,'A minimization aspiration must exceed its ideal.');
    else, assert(x.aspiration<x.ideal,'A maximization aspiration must be below its ideal.'); end
end
assert(~isempty(o.pareto_axes),'Define Pareto comparison axes.');validNames({o.pareto_axes.id});
for j=1:numel(o.pareto_axes)
    x=o.pareto_axes(j);m=cellstr(string(x.members));
    assert(~isempty(m) && all(ismember(m,ids)) && numel(unique(m))==numel(m),'Invalid Pareto members.');
    assert(ismember(x.reduction,{'identity','max_gap'}),'Supported Pareto reductions: identity or max_gap.');
    if strcmp(x.reduction,'identity'), assert(numel(m)==1,'An identity axis requires exactly one objective.'); end
end
if ~isempty(o.constraints), validNames({o.constraints.id}); end
for j=1:numel(o.constraints)
    x=o.constraints(j);assert(ismember(x.response,responses),'Constraint references an unknown response.');
    assert(ismember(x.failure_event,{'greater_than','less_than'}),'Failure event must be greater_than or less_than.');
    assert(isscalar(x.threshold) && isfinite(x.threshold),'Invalid constraint threshold.');prob(x.maximum_probability);
end
assert(ismember(o.reliability_mode,{'central','posterior_predictive'}),'Unsupported reliability mode.');
if o.select_compromise
    m=cellstr(string(o.compromise_members));assert(~isempty(m) && all(ismember(m,ids)) && numel(unique(m))==numel(m),'Invalid compromise members.');
end
nonnegative(o.controller_tolerance);integer(o.designs_per_batch,1);
assert(ismember(o.search.method,{'grid','lhs'}),'Implemented design search: grid or lhs.');integer(o.search.candidate_budget,1);integer(o.search.seed,0);
q=o.integration;
assert(ismember(q.method,{'adaptive_uniform_1d','monte_carlo'}),'Unknown integration method.');
assert(ismember(q.feasibility_rule,{'estimate','upper_confidence'}),'Unknown feasibility rule.');
prob(q.confidence_level);assert(q.confidence_level>0 && q.confidence_level<1,'Confidence level must lie in (0,1).');
integer(q.seed,0);integer(q.samples,2);positive(q.probability_tolerance);positive(q.objective_relative_tolerance);positive(q.objective_denominator_floor);
if strcmp(q.method,'adaptive_uniform_1d')
    assert(numel(o.uncertain_inputs)==1 && strcmp(o.dependence.type,'independent') && strcmp(o.uncertain_inputs.distribution,'uniform'), ...
        'adaptive_uniform_1d requires exactly one independent uniform input. Use monte_carlo for other cases.');
    assert(strcmp(q.feasibility_rule,'estimate'),'Adaptive quadrature has no statistical confidence bound; use estimate.');
    for key={'probability_integration','objective_integration'}
        x=o.(key{1});integer(x.initial_nodes,2);integer(x.maximum_nodes,x.initial_nodes+1);integer(x.minimum_refinements,1);
        assert(x.maximum_nodes>=2^x.minimum_refinements*(x.initial_nodes-1)+1,'Node budget cannot meet minimum refinements.');
    end
    positive(o.probability_integration.absolute_tolerance);positive(o.probability_integration.boundary_factor);
    positive(o.objective_integration.relative_tolerance);positive(o.objective_integration.denominator_floor);
end
assert(ismember(c.assessment.group,c.groups.values),'Unknown assessment scenario.');
ouinternal.ou_check_designs(c,c.assessment.decisions);
end

function required(s,n)
assert(all(isfield(s,n)),'Missing required configuration field. See config.json and README.');
end
function validNames(n)
assert(numel(unique(n))==numel(n) && all(cellfun(@isvarname,n)) && all(cellfun(@numel,n)<=45), ...
    'Identifiers must be unique MATLAB variable names, at most 45 characters.');
end
function n=getNames(s,key)
if isempty(s), n={};else,n={s.(key)};end
end
function integer(x,minimum)
validateattributes(x,{'numeric'},{'scalar','real','finite','integer','>=',minimum});
end
function positive(x)
validateattributes(x,{'numeric'},{'scalar','real','finite','positive'});
end
function nonnegative(x)
validateattributes(x,{'numeric'},{'scalar','real','finite','nonnegative'});
end
function prob(x)
validateattributes(x,{'numeric'},{'scalar','real','finite','>=',0,'<=',1});
end

function a = ou_assess(cfg,group,D,model,predictor)
ouinternal.ou_check_designs(cfg,D);assert(isscalar(group) && ismember(group,cfg.groups.values),'Unknown scenario.');
if strcmp(cfg.optimization.integration.method,'adaptive_uniform_1d')
    a=ouinternal.ou_adaptive(cfg,group,D,model,predictor);
else
    a=ouinternal.ou_mc(cfg,group,D,model,predictor);
end
o=cfg.optimization;limits=reshape([o.constraints.maximum_probability],1,[]);
if strcmp(o.integration.feasibility_rule,'upper_confidence'),check=a.probability_upper;else,check=a.probability;end
a.constraint_feasible=check<=limits;a.feasible=all(a.constraint_feasible,2);
a.group=group;a.designs=D;a.decision_names={o.decisions.input};
a.objective_ids={o.objectives.id};a.constraint_ids=cell(1,numel(o.constraints));
if ~isempty(o.constraints),a.constraint_ids={o.constraints.id};end
a.pareto_axis_ids={o.pareto_axes.id};a.reliability_mode=o.reliability_mode;
a.integration_method=o.integration.method;a.feasibility_rule=o.integration.feasibility_rule;
a=ouinternal.ou_scores(cfg,a);
end

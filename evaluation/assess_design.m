function assessment = assess_design(configFile, group, designs, surrogate)
%ASSESS_DESIGN Propagate uncertain inputs at supplied decisions, without search.
% A = assess_design('config.json') uses assessment.group / assessment.decisions.
% A = assess_design(cfg,group,D,surrogate) reuses an in-memory fitted model.
% D has one row per design; columns follow optimization.decisions.
cfg=ouinternal.ou_config(configFile);ouinternal.ou_validate(cfg);
if nargin<2 || isempty(group),group=cfg.assessment.group;end
if nargin<3 || isempty(designs),designs=cfg.assessment.decisions;end
if nargin<4 || isempty(surrogate)
    saved=load(ouinternal.ou_path(cfg.root,cfg.files.model),'surrogate');surrogate=saved.surrogate;
end
assessment=ouinternal.ou_assess(cfg,group,designs,surrogate,@evaluate_surrogate);
end

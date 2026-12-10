function verification = verify_selected_design(configFile,results,groupIndex,newSeed,nSamples)
%VERIFY_SELECTED_DESIGN Fresh, fixed-budget MC assessment of a selected design.
% Supply a seed different from the search assessment seed. This checks MC
% integration at a now-fixed design, not surrogate truth or global optimality.
c=ouinternal.ou_config(configFile);a=results.groups{groupIndex};
assert(~isempty(a.best_index),'This scenario has no selected candidate.');
assert(isequaln(results.config,rmfield(c,'root')),'Use the same search configuration before verification overrides.');
validateattributes(newSeed,{'numeric'},{'scalar','integer','nonnegative'});
assert(newSeed~=c.optimization.integration.seed,'Verification seed must differ from the search assessment seed.');
c.optimization.integration.method='monte_carlo';c.optimization.integration.seed=newSeed;
c.optimization.integration.samples=nSamples;c.optimization.integration.feasibility_rule='upper_confidence';
s=load(ouinternal.ou_path(c.root,c.files.model),'surrogate');
assert(strcmp(s.surrogate.createdAt,results.modelCreatedAt),'Verification model differs from the search model.');
verification=assess_design(c,a.group,a.designs(a.best_index,:),s.surrogate);
verification.verificationConfig=rmfield(c,'root');
verification.interpretation='Independent MC integration at the fixed selected design; original-model validation is still required.';
end

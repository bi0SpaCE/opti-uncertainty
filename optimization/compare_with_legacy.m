function comparison = compare_with_legacy(configFile,legacyResultsFile,newResults)
%COMPARE_WITH_LEGACY Compare v2 pilot run against a saved v1 optimization_results MAT.
% Use the same fitted model, input CSV,
% full 51-by-51 grid, levels and adaptive integration settings for parity.
c=ouinternal.ou_config(configFile);old=load(legacyResultsFile,'results');old=old.results;
if nargin<3,newResults=optimize_surrogate(configFile);end
assert(numel(old.groups)==numel(newResults.groups),'Scenario count differs.');
tol=c.verification.relative_tolerance;rows=cell(numel(old.groups),4);
for k=1:numel(old.groups)
    a=old.groups{k};b=newResults.groups{k};
    assert(a.group==b.group && isequal(a.designs,b.designs),'Scenario/candidate order differs.');
    assert(isequal(a.objective_names,{c.optimization.objectives.response}),'Objective order differs.');
    ep=max(abs(a.probability(:)-b.probability(:)));
    em=max(abs(a.integrated_objectives(:)-b.objective_values(:))./max(1,abs(a.integrated_objectives(:))));
    assert(ep<=tol && em<=tol,'Integrated probability/objective parity failed.');
    assert(isequal(a.table.feasible,b.feasible) && isequal(a.table.pareto,b.pareto),'Feasibility or Pareto membership differs.');
    assert(isequal(a.best_index,b.best_index),'Selected design differs.');
    rows(k,:)={a.group,ep,em,true};
end
comparison=cell2table(rows,'VariableNames',{'Group','MaxProbabilityError','MaxRelativeObjectiveError','Passed'});
disp(comparison);
end

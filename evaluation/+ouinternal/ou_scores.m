function a = ou_scores(c,a)
o=c.optimization;obj=o.objectives;ids={obj.id};
% This formula handles minimization AND maximization without clipping gaps.
a.gaps=(a.objective_values-[obj.ideal])./([obj.aspiration]-[obj.ideal]);
a.pareto_values=zeros(size(a.designs,1),numel(o.pareto_axes));a.axis_controllers=cell(1,numel(o.pareto_axes));
for j=1:numel(o.pareto_axes)
    ax=o.pareto_axes(j);[~,ix]=ismember(cellstr(string(ax.members)),ids);
    g=a.gaps(:,ix);v=max(g,[],2);a.pareto_values(:,j)=v;
    tied=abs(g-v)<=o.controller_tolerance*max(1,abs(v));
    a.axis_controllers{j}=controllers(tied,ids(ix));
end
a.pareto=false(size(a.feasible));a.pareto(a.feasible)=ouinternal.ou_pareto(a.pareto_values(a.feasible,:));
a.compromise_score=nan(size(a.feasible));a.overall_controller=strings(size(a.feasible));a.best_index=[];
if o.select_compromise
    [~,ix]=ismember(cellstr(string(o.compromise_members)),ids);G=a.gaps(:,ix);
    a.compromise_score=max(G,[],2);
    tied=abs(G-a.compromise_score)<=o.controller_tolerance*max(1,abs(a.compromise_score));
    a.overall_controller=controllers(tied,ids(ix));
    valid=find(a.feasible);
    if ~isempty(valid)
        [~,order]=sortrows([a.compromise_score(valid) sum(G(valid,:),2) valid],[1 2 3]);a.best_index=valid(order(1));
    end
end
a.status='feasible_candidates_available';
if ~any(a.feasible),a.status='no_feasible_candidate';
elseif ~isempty(a.best_index)
    if a.numerical_review(a.best_index),a.status='selected_candidate_requires_numerical_review';else,a.status='selected_candidate';end
end
T=array2table(a.designs,'VariableNames',strcat('design_',{o.decisions.input}));
T.group=repmat(a.group,height(T),1);
for j=1:numel(obj)
    T.(['objective_' obj(j).id])=a.objective_values(:,j);T.(['gap_' obj(j).id])=a.gaps(:,j);
    T.(['error_' obj(j).id])=a.objective_error(:,j);
end
for j=1:numel(o.constraints)
    id=o.constraints(j).id;T.(['pf_' id])=a.probability(:,j);
    T.(['pf_lower_' id])=a.probability_lower(:,j);T.(['pf_upper_' id])=a.probability_upper(:,j);
    T.(['pf_error_' id])=a.probability_error(:,j);T.(['feasible_' id])=a.constraint_feasible(:,j);
end
for j=1:numel(o.pareto_axes)
    id=o.pareto_axes(j).id;T.(['axis_' id])=a.pareto_values(:,j);T.(['controller_' id])=a.axis_controllers{j};
end
T.feasible=a.feasible;T.pareto=a.pareto;T.compromise_score=a.compromise_score;
T.overall_controller=a.overall_controller;T.numerical_review=a.numerical_review;
T.probability_nodes=a.probability_nodes;T.objective_nodes=a.objective_nodes;
a.table=T;a.selected_table=T(a.best_index,:);a.pareto_table=T(a.pareto,:);
end
function s=controllers(tied,names)
s=strings(size(tied,1),1);
for k=1:numel(s),s(k)=strjoin(string(names(tied(k,:))),' | ');end
end

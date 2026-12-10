function a = ou_adaptive(c,group,D,model,predictor)
% Original one-uniform-input integration generalized to any number of decisions,
% outputs and separate upper/lower-tail constraints. Arithmetic retained.
o=c.optimization;nc=numel(o.constraints);
q=o.probability_integration;n=q.initial_nodes;
P=probabilityAt(n,D);active=(1:size(D,1))';change=inf(size(P));nodes=n*ones(size(D,1),1);iteration=0;
limits=reshape([o.constraints.maximum_probability],1,[]);
if nc==0,active=[];end
while ~isempty(active) && n<q.maximum_nodes
    n=min(2*(n-1)+1,q.maximum_nodes);next=probabilityAt(n,D(active,:));delta=abs(next-P(active,:));
    switched=any((next<=limits)~=(P(active,:)<=limits),2);
    P(active,:)=next;change(active,:)=delta;nodes(active)=n;iteration=iteration+1;
    near=any(abs(next-limits)<=q.boundary_factor*max(delta,q.absolute_tolerance),2);
    refine=any(delta>q.absolute_tolerance,2) | switched | near;
    if iteration<q.minimum_refinements,refine(:)=true;end
    active=active(refine);
end
a.probability=P;a.probability_error=change;a.probability_nodes=nodes;
q=o.objective_integration;n=q.initial_nodes;
M=meansAt(n,D);active=(1:size(D,1))';change=inf(size(M));nodes=n*ones(size(D,1),1);iteration=0;
while ~isempty(active) && n<q.maximum_nodes
    n=min(2*(n-1)+1,q.maximum_nodes);next=meansAt(n,D(active,:));
    delta=abs(next-M(active,:))./max(max(abs(next),abs(M(active,:))),q.denominator_floor);
    M(active,:)=next;change(active,:)=delta;nodes(active)=n;iteration=iteration+1;
    refine=any(delta>q.relative_tolerance,2);
    if iteration<q.minimum_refinements,refine(:)=true;end
    active=active(refine);
end
a.objective_values=M;a.objective_error=change;a.objective_nodes=nodes;
a.probability_lower=nan(size(P));a.probability_upper=nan(size(P));
near=any(abs(P-limits)<=max(a.probability_error,o.probability_integration.absolute_tolerance),2);
a.numerical_review=any(a.probability_error>o.probability_integration.absolute_tolerance,2) | ...
    any(change>q.relative_tolerance,2) | near;
a.error_definition='Successive refinements: relative objective change and absolute probability change. Not guaranteed error bounds.';

    function out=probabilityAt(count,designs)
        z=linspace(o.uncertain_inputs.lower,o.uncertain_inputs.upper,count)';out=zeros(size(designs,1),nc);
        if nc==0,return;end
        names=unique({o.constraints.response},'stable');[~,map]=ismember({o.constraints.response},names);
        need=strcmp(o.reliability_mode,'posterior_predictive');
        for first=1:o.designs_per_batch:size(designs,1)
            ids=first:min(first+o.designs_per_batch-1,size(designs,1));X=ouinternal.ou_query(c,designs(ids,:),z);
            p=predictor(c,group,X,model,names,need);
            for j=1:nc
                ct=o.constraints(j);idx=map(j);
                if need
                    isLog=strcmp(c.outputs(strcmp({c.outputs.name},ct.response)).transform,'natural_log');
                    v=ouinternal.ou_tail(p.location_transformed(:,idx),p.sd_transformed(:,idx),ct.threshold,isLog,ct.failure_event);
                    value=trapz(z,reshape(v,count,numel(ids)),1)/(z(end)-z(1));
                else
                    v=reshape(p.central(:,idx),count,numel(ids));t=ct.threshold;
                    if strcmp(ct.failure_event,'less_than'),v=-v;t=-t;end
                    value=ouinternal.ou_uniform_exceedance(v,t);
                end
                out(ids,j)=value';
            end
        end
    end
    function out=meansAt(count,designs)
        z=linspace(o.uncertain_inputs.lower,o.uncertain_inputs.upper,count)';out=zeros(size(designs,1),numel(o.objectives));
        names=unique({o.objectives.response},'stable');[~,map]=ismember({o.objectives.response},names);
        need=any(strcmp({o.objectives.prediction},'posterior_mean'));
        for first=1:o.designs_per_batch:size(designs,1)
            ids=first:min(first+o.designs_per_batch-1,size(designs,1));X=ouinternal.ou_query(c,designs(ids,:),z);
            p=predictor(c,group,X,model,names,need);
            for j=1:numel(o.objectives)
                if strcmp(o.objectives(j).prediction,'central'),Y=p.central(:,map(j));else,Y=p.mean(:,map(j));end
                out(ids,j)=(trapz(z,reshape(Y,count,numel(ids)),1)/(z(end)-z(1)))';
            end
        end
    end
end

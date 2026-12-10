function [Y,V] = ou_integrands(c,group,X,model,predictor)
% Evaluate every response once; repeated objective/constraint references are OK.
o=c.optimization;needSD=strcmp(o.reliability_mode,'posterior_predictive') || any(strcmp({o.objectives.prediction},'posterior_mean'));
p=predictor(c,group,X,model,{c.outputs.name},needSD);
Y=zeros(size(X,1),numel(o.objectives));V=zeros(size(X,1),numel(o.constraints));
for j=1:numel(o.objectives)
    idx=find(strcmp({c.outputs.name},o.objectives(j).response));
    if strcmp(o.objectives(j).prediction,'central'),Y(:,j)=p.central(:,idx);else,Y(:,j)=p.mean(:,idx);end
end
for j=1:numel(o.constraints)
    ct=o.constraints(j);idx=find(strcmp({c.outputs.name},ct.response));
    if strcmp(o.reliability_mode,'central')
        if strcmp(ct.failure_event,'greater_than'),V(:,j)=p.central(:,idx)>ct.threshold;
        else,V(:,j)=p.central(:,idx)<ct.threshold;end
    else
        V(:,j)=ouinternal.ou_tail(p.location_transformed(:,idx),p.sd_transformed(:,idx),ct.threshold, ...
            strcmp(c.outputs(idx).transform,'natural_log'),ct.failure_event);
    end
end
assert(all(isfinite(Y(:))) && all(isfinite(V(:))),'Nonfinite objective or probability integrand.');
end

function X = ou_query(c,D,Z)
o=c.optimization;names={c.inputs.name};n=size(Z,1);
X=zeros(size(D,1)*n,numel(names));
[~,dc]=ismember({o.decisions.input},names);X(:,dc)=repelem(D,n,1);
if ~isempty(o.uncertain_inputs)
    [~,uc]=ismember({o.uncertain_inputs.input},names);X(:,uc)=repmat(Z,size(D,1),1);
end
for j=1:numel(o.fixed_inputs)
    X(:,strcmp(names,o.fixed_inputs(j).input))=o.fixed_inputs(j).value;
end
end

function D = ou_candidates(cfg)
o=cfg.optimization; p=numel(o.decisions); budget=o.search.candidate_budget;
if strcmp(o.search.method,'grid')
    axes=cell(1,p);
    for j=1:p
        d=o.decisions(j);
        if strcmp(d.type,'discrete'),v=d.values(:)';
        else
            v=linspace(d.lower,d.upper,d.points);
            if strcmp(d.type,'integer'),v=round(v);end
        end
        axes{j}=unique(v,'sorted');
    end
    counts=cellfun(@numel,axes);
    assert(sum(log(counts))<=log(budget)+eps(log(budget)), ...
        'Cartesian grid exceeds candidate_budget. Reduce points, raise the budget deliberately, or select lhs.');
    grid=cell(1,p);[grid{:}]=ndgrid(axes{:});
    D=zeros(numel(grid{1}),p);for j=1:p,D(:,j)=grid{j}(:);end
else
    s=RandStream('mt19937ar','Seed',o.search.seed);D=zeros(budget,p);
    for j=1:p
        % Independent randomized Latin hypercube coordinates.
        [~,order]=sort(rand(s,budget,1));u=(order-1+rand(s,budget,1))/budget;
        d=o.decisions(j);
        if strcmp(d.type,'continuous'),D(:,j)=d.lower+u*(d.upper-d.lower);
        elseif strcmp(d.type,'integer'),D(:,j)=d.lower+floor(u*(d.upper-d.lower+1));
        else,v=d.values(:);D(:,j)=v(min(1+floor(u*numel(v)),numel(v)));end
    end
    D=unique(D,'rows','stable');
end
ouinternal.ou_check_designs(cfg,D);
end

function ou_check_designs(cfg,D)
d=cfg.optimization.decisions;
assert(isnumeric(D) && ismatrix(D) && ~isempty(D) && all(isfinite(D(:))) && size(D,2)==numel(d), ...
    'Design rows must follow optimization.decisions order.');
for j=1:numel(d)
    if strcmp(d(j).type,'discrete')
        assert(all(ismember(D(:,j),d(j).values)),'Design contains an inadmissible discrete value.');
    else
        assert(all(D(:,j)>=d(j).lower & D(:,j)<=d(j).upper),'Design outside configured search domain.');
        if strcmp(d(j).type,'integer'),assert(all(D(:,j)==fix(D(:,j))),'Noninteger decision value.');end
    end
end
end

function keep = ou_pareto(F)
% All coordinates minimized. Exact duplicate nondominated rows are retained.
n=size(F,1);keep=true(n,1);
if size(F,2)==2
    keep=false(n,1);[S,order]=sortrows(F,[1 2]);bestSecond=Inf;first=1;
    while first<=n
        last=first;while last<n && S(last+1,1)==S(first,1),last=last+1;end
        groupBest=S(first,2);
        if groupBest<bestSecond,ids=order(first:last);keep(ids(S(first:last,2)==groupBest))=true;end
        bestSecond=min(bestSecond,groupBest);first=last+1;
    end
else
    for i=1:n
        keep(i)=~any(all(F<=F(i,:),2) & any(F<F(i,:),2));
    end
end
end

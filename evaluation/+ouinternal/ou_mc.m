function a = ou_mc(c,group,D,model,predictor)
o=c.optimization;q=o.integration;Z=ouinternal.ou_samples(c,q.seed,q.samples);n=size(Z,1);
nd=size(D,1);no=numel(o.objectives);nc=numel(o.constraints);
a.objective_values=zeros(nd,no);a.objective_error=zeros(nd,no);
a.probability=zeros(nd,nc);a.probability_error=zeros(nd,nc);
a.probability_lower=zeros(nd,nc);a.probability_upper=zeros(nd,nc);
alpha=1-q.confidence_level;z=sqrt(2)*erfinv(q.confidence_level);
for k=1:nd
    X=ouinternal.ou_query(c,D(k,:),Z);[Y,V]=ouinternal.ou_integrands(c,group,X,model,predictor);
    a.objective_values(k,:)=mean(Y,1);a.probability(k,:)=mean(V,1);
    if n==1
        % No physical uncertain inputs: integration is a single exact query.
        a.probability_lower(k,:)=a.probability(k,:);a.probability_upper(k,:)=a.probability(k,:);
        continue
    end
    a.objective_error(k,:)=z*std(Y,0,1)/sqrt(n); % CLT half width; not a GP credible interval
    if strcmp(o.reliability_mode,'central')
        hits=sum(V,1);low=zeros(1,nc);high=ones(1,nc);
        ids=hits>0;low(ids)=betainv(alpha/2,hits(ids),n-hits(ids)+1);
        ids=hits<n;high(ids)=betainv(1-alpha/2,hits(ids)+1,n-hits(ids));
    else
        % Hoeffding interval for IID bounded tail-probability integrands.
        radius=sqrt(log(2/alpha)/(2*n));
        low=max(0,a.probability(k,:)-radius);high=min(1,a.probability(k,:)+radius);
    end
    a.probability_lower(k,:)=low;a.probability_upper(k,:)=high;
    a.probability_error(k,:)=max(a.probability(k,:)-low,high-a.probability(k,:));
end
relative=a.objective_error./max(abs(a.objective_values),q.objective_denominator_floor);
limits=reshape([o.constraints.maximum_probability],1,[]);
near=any(a.probability_lower<=limits & a.probability_upper>=limits,2);
a.numerical_review=any(relative>q.objective_relative_tolerance,2) | any(a.probability_error>q.probability_tolerance,2) | near;
a.probability_nodes=repmat(n,nd,1);a.objective_nodes=repmat(n,nd,1);
a.error_definition='Objective: approximate CLT half width. Probability: marginal MC interval half width; no model-error allowance.';
a.uncertain_samples=Z;a.sampling_seed=q.seed;a.confidence_level=q.confidence_level;
end

function Z = ou_samples(cfg,seed,n)
% IID realizations of physical inputs; never samples GP marginal predictions.
o=cfg.optimization;u=o.uncertain_inputs;p=numel(u);
if p==0,Z=zeros(1,0);return;end
s=RandStream('mt19937ar','Seed',seed);
if strcmp(o.dependence.type,'empirical_joint')
    T=readtable(ouinternal.ou_path(cfg.root,o.dependence.joint_sample_file));
    assert(all(ismember({u.input},T.Properties.VariableNames)),'Joint CSV is missing uncertain-input columns.');
    A=T{:,{u.input}};
    assert(isnumeric(A) && ~isempty(A) && all(isfinite(A(:))),'Invalid empirical joint sample.');
    [~,cols]=ismember({u.input},{cfg.inputs.name});lo=[cfg.inputs.lower];hi=[cfg.inputs.upper];
    assert(all(all(A>=lo(cols) & A<=hi(cols))),'Joint samples exceed the calibrated domain.');
    % Whole rows sampled together, preserving the supplied empirical dependence.
    Z=A(1+floor(rand(s,n,1)*size(A,1)),:);return
end
U=rand(s,n,p);Z=zeros(n,p);
for j=1:p
    x=u(j);v=U(:,j);
    switch x.distribution
        case 'uniform'
            Z(:,j)=x.lower+(x.upper-x.lower)*v;
        case 'triangular'
            t=(x.mode-x.lower)/(x.upper-x.lower);left=v<t;
            Z(left,j)=x.lower+sqrt(v(left)*(x.upper-x.lower)*(x.mode-x.lower));
            Z(~left,j)=x.upper-sqrt((1-v(~left))*(x.upper-x.lower)*(x.upper-x.mode));
        case 'beta'
            Z(:,j)=x.lower+(x.upper-x.lower)*betainv(v,x.shape1,x.shape2);
        case 'truncated_normal'
            a=0.5*erfc(-(x.lower-x.mean)/(sqrt(2)*x.std));
            b=0.5*erfc(-(x.upper-x.mean)/(sqrt(2)*x.std));
            assert(b>a && a>=0 && b<=1,'Truncated normal probability mass is numerically unresolved.');
            w=a+v*(b-a);assert(all(w>0 & w<1),'Extreme normal truncation cannot be sampled reliably.');
            Z(:,j)=x.mean+x.std*sqrt(2)*erfinv(2*w-1);
        case 'discrete'
            edges=cumsum(x.probabilities(:));edges(end)=1;
            idx=1+sum(v>=edges',2);values=x.values(:);Z(:,j)=values(idx);
    end
end
assert(all(isfinite(Z(:))),'Nonfinite uncertainty sample.');
end

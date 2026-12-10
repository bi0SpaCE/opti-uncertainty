function report = run_tests(runGPSmoke)
%RUN_TESTS Analytic numerical checks plus optional fitrgp end-to-end smoke test.
% report=run_tests(false) tests propagation/search without fitting any GP.
% report=run_tests(true) also trains four GPs on the synthetic six-input CSV.
% Statistics and Machine Learning Toolbox is needed for betainv and the GP test.
if nargin<1,runGPSmoke=true;end
root=fullfile(fileparts(mfilename('fullpath')),'config');c=ouinternal.ou_config(fullfile(root,'config_synthetic.json'));
names={};durations=[];
run('Configuration examples',@configExamples);
run('Arbitrary-dimensional grid and budget guard',@gridCheck);
run('Three-dimensional Pareto and exact duplicates',@paretoCheck);
run('Strict thresholds and point-mass tails',@tailCheck);
run('One-dimensional integration with three decisions and three constraints',@adaptiveCheck);
run('Two uncertain inputs and analytic moments',@mcCheck);
run('Posterior-predictive probability integration and confidence bounds',@posteriorCheck);
run('No uncertain input and no constraint',@deterministicCheck);
run('Empirical joint dependence is preserved',@jointCheck);
run('Distribution families respect their supports',@distributionCheck);
run('Nonzero MC upper bound after zero observed failures',@zeroFailureCheck);
run('Invalid configurations fail explicitly',@validationCheck);
run('Objective orientation and aspiration normalization',@scoreCheck);
run('Latent variance recovery and invalid covariance rejection',@varianceCheck);
if runGPSmoke,run('GP training, persistence, evaluation and optimization',@gpCheck);end
report=table(string(names(:)),durations(:),'VariableNames',{'Test','Seconds'});disp(report);

    function run(name,fn)
        t=tic;fn();names{end+1}=name;durations(end+1)=toc(t);fprintf('PASS: %s\n',name);
    end
    function configExamples()
        paper=validate_configuration(fullfile(root,'..','..','..','config.json'));
        assert(paper.assessment.group==7 && paper.prediction.query.group==7);
        assert(isequal(paper.optimization.groups,7) && isequal(paper.kriging_plots.groups,7));
        validate_configuration(fullfile(root,'config_synthetic.json'));
        validate_configuration(fullfile(root,'config_synthetic_joint.json'));
    end
    function gridCheck()
        z=c;z.optimization.search.method='grid';
        for jj=1:3,z.optimization.decisions(jj).points=3;end
        D=ouinternal.ou_candidates(z);assert(isequal(size(D),[27 3]));assert(isequal(D(1,:),[0 0 0]) && isequal(D(end,:),[1 1 1]));
        z.optimization.search.candidate_budget=26;mustFail(@()ouinternal.ou_candidates(z));
        z=c;z.optimization.decisions(2).type='integer';
        z.optimization.decisions(3).type='discrete';z.optimization.decisions(3).values=[0 .3 1];
        D=ouinternal.ou_candidates(z);assert(all(ismember(D(:,2),[0 1])) && all(ismember(D(:,3),[0 .3 1])));
        assert(isequal(D,ouinternal.ou_candidates(z)),'Search seed is not reproducible.');
    end
    function paretoCheck()
        F=[0 1 1;1 0 1;1 1 0;2 2 2;0 1 1];assert(isequal(ouinternal.ou_pareto(F),logical([1;1;1;0;1])));
        assert(isequal(ouinternal.ou_pareto([1 2;2 1;2 2;1 2]),logical([1;1;0;1])));
    end
    function tailCheck()
        assert(abs(ouinternal.ou_uniform_exceedance([0;1],.7)-.3)<1e-12);
        assert(ouinternal.ou_uniform_exceedance([1;1],1)==0);
        assert(ouinternal.ou_tail(1,0,1,false,'greater_than')==0 && ouinternal.ou_tail(1,0,1,false,'less_than')==0);
        assert(ouinternal.ou_tail(0,1,0,false,'greater_than')==.5);
        assert(ouinternal.ou_tail(0,1,0,true,'greater_than')==1);
    end
    function adaptiveCheck()
        z=oneUniform();a=ouinternal.ou_assess(z,1,[.4 .4 .4],[],@analytic);
        assert(max(abs(a.objective_values-[11.35 .66 1.4]))<1e-10);
        assert(abs(a.probability(1)-.3)<1e-10 && a.probability(2)==0 && a.probability(3)==0);
        % A plateau at the threshold must not be counted as strict failure.
        z.optimization.constraints(3).threshold=.66;a=ouinternal.ou_assess(z,1,[.4 .4 .4],[],@analytic);
        assert(a.probability(3)==0);
    end
    function mcCheck()
        z=c;z.optimization.integration.samples=20000;
        a=ouinternal.ou_assess(z,1,[.4 .4 .4],[],@analytic);
        assert(max(abs(a.objective_values-[11.35 .66 1.4]))<.02);
        assert(abs(a.probability(1)-.08)<.015); % P(U1+U2 > 1.6)
        b=ouinternal.ou_assess(z,1,[.4 .4 .4],[],@analytic);assert(isequal(a.probability,b.probability));
        assert(all(a.probability_lower<=a.probability & a.probability_upper>=a.probability));
    end
    function posteriorCheck()
        z=c;z.optimization.reliability_mode='posterior_predictive';
        for jj=1:numel(z.optimization.objectives),z.optimization.objectives(jj).prediction='posterior_mean';end
        a=ouinternal.ou_assess(z,1,[.4 .4 .4],[],@analyticWithUncertainty);
        assert(all(a.probability>=0 & a.probability<=1));
        assert(all(a.probability_lower<=a.probability & a.probability_upper>=a.probability));
        assert(all(a.probability_error>0));
    end
    function deterministicCheck()
        z=c;z.optimization.uncertain_inputs=struct('input',{});
        z.optimization.fixed_inputs=[z.optimization.fixed_inputs struct('input','u1','value',.5) struct('input','u2','value',.5)];
        z.optimization.constraints=z.optimization.constraints([]);ouinternal.ou_validate(z);
        a=ouinternal.ou_assess(z,1,[.4 .4 .4],[],@analytic);
        assert(isempty(a.probability) && a.feasible && all(a.objective_error==0));
        assert(max(abs(a.objective_values-[11.35 .66 1.4]))<1e-12);
    end
    function jointCheck()
        z=ouinternal.ou_config(fullfile(root,'config_synthetic_joint.json'));Z=ouinternal.ou_samples(z,93,1000);
        assert(all(Z(:,1)==Z(:,2)),'Joint rows were broken into independent columns.');
    end
    function distributionCheck()
        variants={struct('input','u1','distribution','triangular','lower',0,'upper',1,'mode',.3), ...
            struct('input','u1','distribution','beta','lower',0,'upper',1,'shape1',2,'shape2',3), ...
            struct('input','u1','distribution','truncated_normal','lower',0,'upper',1,'mean',.5,'std',.2), ...
            struct('input','u1','distribution','discrete','values',[0 .2 1],'probabilities',[.2 .3 .5])};
        for jj=1:numel(variants)
            z=oneUniform();z.optimization.integration.method='monte_carlo';z.optimization.uncertain_inputs=variants{jj};ouinternal.ou_validate(z);
            Z=ouinternal.ou_samples(z,18,2000);assert(all(Z>=0 & Z<=1));
        end
    end
    function zeroFailureCheck()
        z=c;z.optimization.constraints(1).threshold=100;
        a=ouinternal.ou_assess(z,1,[.4 .4 .4],[],@analytic);
        assert(a.probability(1)==0 && a.probability_upper(1)>0);
        z.optimization.constraints(1).maximum_probability=0;
        a=ouinternal.ou_assess(z,1,[.4 .4 .4],[],@analytic);assert(~a.constraint_feasible(1));
    end
    function validationCheck()
        z=c;z.optimization.uncertain_inputs(1).input='d1';mustFail(@()ouinternal.ou_validate(z));
        z=c;z.optimization.objectives(1).aspiration=16;mustFail(@()ouinternal.ou_validate(z));
        z=c;z.optimization.uncertain_inputs(1).distribution='normal';mustFail(@()ouinternal.ou_validate(z));
        z=c;z.optimization.integration.method='adaptive_uniform_1d';mustFail(@()ouinternal.ou_validate(z));
    end
    function scoreCheck()
        a=ouinternal.ou_assess(c,1,[.4 .4 .4],[],@analytic);a.objective_values=[c.optimization.objectives.aspiration];
        a=ouinternal.ou_scores(c,a);assert(all(a.gaps==1));
        a.objective_values=[c.optimization.objectives.ideal];a=ouinternal.ou_scores(c,a);assert(all(a.gaps==0));
    end
    function varianceCheck()
        % A one-observation GP has an analytic latent variance. Inject an
        % invalid response-minus-noise result to exercise the recovery path.
        gp=struct('Sigma',.2,'PredictMethod','exact','PredictorLocation',[], ...
            'PredictorScale',[],'X',0,'KernelInformation', ...
            struct('Name','ardsquaredexponential','KernelParameters',[.7;1.5]));
        q=[0;.3;.9];sf2=1.5^2;cross=sf2*exp(-q.^2/(2*.7^2));
        expected=sf2-cross.^2/(sf2+gp.Sigma^2);
        [v,d]=ouinternal.ou_latent_variance(gp,q,zeros(3,1),1e-10);
        assert(max(abs(v-expected))<1e-12 && d.direct_recomputations==3);
        [v,d]=ouinternal.ou_latent_variance(gp,q,sqrt(expected+gp.Sigma^2),1e-10);
        assert(max(abs(v-expected))<1e-12 && d.direct_recomputations==0);
        [v,d]=ouinternal.ou_latent_variance(gp,0,sqrt(gp.Sigma^2-1e-12),1e-10);
        assert(v==0 && d.roundoff_clips==1 && d.direct_recomputations==0);
        % Validate all supported correlation families away from a training node.
        kernels={'ardmatern52','ardmatern32','ardexponential'};
        t=.3/.7;rho=[(1+sqrt(5)*t+5*t^2/3)*exp(-sqrt(5)*t), ...
            (1+sqrt(3)*t)*exp(-sqrt(3)*t),exp(-t)];
        for jj=1:numel(kernels)
            gp.KernelInformation.Name=kernels{jj};
            v=ouinternal.ou_latent_variance(gp,.3,0,1e-10);
            assert(abs(v-(sf2-(sf2*rho(jj))^2/(sf2+gp.Sigma^2)))<1e-12);
        end
        gp.X=[0;0];gp.Sigma=0;
        mustFail(@()ouinternal.ou_latent_variance(gp,0,NaN,1e-10));
        % Force recovery with a singular covariance and positive residual noise
        % too small to be represented on its diagonal; it must fail explicitly.
        gp.Sigma=1e-10;
        mustFail(@()ouinternal.ou_latent_variance(gp,0,0,0));
    end
    function gpCheck()
        folder=tempname;mkdir(folder);cleanup=onCleanup(@()rmdir(folder,'s')); %#ok<NASGU>
        z=c;z.data.file=ouinternal.ou_path(c.root,c.data.file);z.root=folder;
        z.files.model='smoke.mat';z.files.results='results';z.files.evaluation_results='evaluation';z.plots.enabled=false;
        z.optimization.search.method='grid';z.optimization.search.candidate_budget=8;
        for jj=1:3,z.optimization.decisions(jj).points=2;end
        z.optimization.integration.samples=256;
        path=fullfile(folder,'config.json');fid=fopen(path,'w');fprintf(fid,'%s',jsonencode(rmfield(z,'root')));fclose(fid);
        [s,~]=run_training(path);p=run_evaluation('conditional',path);
        assert(all(p.sd>=0) && all(p.lower<=p.upper));
        % Compare direct covariance recovery with ordinary MATLAB prediction
        % away from training nodes whenever the native subtraction is valid.
        Q=z.prediction.query.points;
        for jj=1:numel(z.outputs)
            m=s.models{1,jj};if m.constant,continue;end
            Qs=(Q-m.lb)./(m.ub-m.lb);
            [~,nativeSD]=predict(m.gp,Qs);nativeVariance=nativeSD.^2-m.gp.Sigma^2;
            [direct,d]=ouinternal.ou_latent_variance(m.gp,Qs,zeros(size(nativeSD)),1e-10);
            assert(d.direct_recomputations==numel(nativeSD));
            scale=max(1,m.gp.KernelInformation.KernelParameters(end)^2);
            good=nativeVariance>=0;
            assert(all(abs(direct(good)-nativeVariance(good))<1e-7*scale));
        end
        A=run_evaluation('assess',path);assert(size(A.objective_values,2)==3 && size(A.probability,2)==3);
        R=run_optimization(path);assert(R.candidate_count==8 && height(R.groups{1}.table)==8);
        % Independent synthetic observations test the validation entry point.
        Xv=[.13 .27 .41 .56 .72 .38;.81 .62 .44 .29 .17 .53];
        truth=analytic(z,1,Xv,[],{z.outputs.name},false);
        V=array2table(Xv,'VariableNames',{z.inputs.name});
        V.(z.data.group_column)=ones(size(Xv,1),1);
        for jj=1:numel(z.outputs),V.(z.outputs(jj).name)=truth.central(:,jj);end
        validationFile=fullfile(folder,'validation.csv');writetable(V,validationFile);
        metrics=validate_surrogate(path,validationFile);
        assert(height(metrics)==numel(z.outputs) && all(isfinite(metrics.CentralRMSE)));
        % The stored training CSV must not pass as an independent validation set.
        mustFail(@()validate_surrogate(path,z.data.file));
    end
    function z=oneUniform()
        z=c;z.optimization.uncertain_inputs=z.optimization.uncertain_inputs(1);
        z.optimization.fixed_inputs=[z.optimization.fixed_inputs struct('input','u2','value',.5)];
        z.optimization.integration.method='adaptive_uniform_1d';z.optimization.integration.feasibility_rule='estimate';
        z.optimization.constraints(1).threshold=1.6;ouinternal.ou_validate(z);
    end
end

function p=analytic(c,group,X,model,names,needSD) %#ok<INUSD>
% Analytic stand-in tests integration/search independently of GP fitting.
lookup=@(name)X(:,strcmp({c.inputs.name},name));
d1=lookup('d1');d2=lookup('d2');d3=lookup('d3');u1=lookup('u1');u2=lookup('u2');t=lookup('ambient');
Y=[10+2*d1+d2-d3+u1+.1*t,d1+u1+u2,d2+2*u1-u2,d3.^2+u2];
[~,ix]=ismember(names,{'benefit','quality1','quality2','resource'});Y=Y(:,ix);
p.central=Y;p.mean=Y;p.location_transformed=Y;p.sd_transformed=zeros(size(Y));
end
function mustFail(f)
failed=false;try,f();catch,failed=true;end
assert(failed,'Expected validation failure did not occur.');
end
function p=analyticWithUncertainty(c,group,X,model,names,needSD)
p=analytic(c,group,X,model,names,needSD);p.sd_transformed(:)=.1;
end

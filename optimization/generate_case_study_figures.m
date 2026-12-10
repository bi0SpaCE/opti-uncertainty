function reportDirectory = generate_case_study_figures(configFile, results)
%GENERATE_CASE_STUDY_FIGURES Figures and tables for the implemented pilot.
% From the repository root, run setup_optuncert, then call this function:
%   reportDirectory = generate_case_study_figures(paths.config);
% To reuse results from the CURRENT configuration and trained model:
%   reportDirectory = generate_case_study_figures(paths.config, results);
% Requires the existing train/evaluate/optimize_surrogate functions and a
% trained MAT file. This reporting function does not train or alter models.
% All physical/model/optimization values are read from configFile.
% Output: six figure sets and an optional plastic slice per group (PNG/PDF),
% CSV source values, fit diagnostics, preference levels and result summaries.

if nargin < 1, configFile = fullfile(fileparts(mfilename('fullpath')),'..','config.json'); end
[ok,attr] = fileattrib(configFile); assert(ok,'Configuration not found.');
configFile = attr.Name; root = fileparts(configFile);
addpath(root);
cfg = validate_configuration(configFile);
assert(cfg.schema_version==2,'Use the general framework schema v2.');
assert(exist('evaluate_surrogate','file')==2 && exist('optimize_surrogate','file')==2, ...
    'Run setup_optuncert from the repository root first.');
modelFile = resolvePath(root,cfg.files.model);
assert(isfile(modelFile),'Run train_surrogate(configFile) first, using the authoritative dataset.');
loaded = load(modelFile,'surrogate','trainingData'); model = loaded.surrogate;
assert(isfield(loaded,'trainingData'), ...
    'This report requires the framework MAT with its saved trainingData. Use the current training stage.');
T = loaded.trainingData;
opts = detectImportOptions(resolvePath(root,cfg.data.file));
textCols = intersect(cellstr(string(cfg.data.text_columns)),opts.VariableNames);
if ~isempty(textCols), opts = setvartype(opts,textCols,'string'); end
current = readtable(resolvePath(root,cfg.data.file),opts);
cols = [{cfg.data.row_id_column,cfg.data.group_column} {cfg.inputs.name} {cfg.outputs.name}];
a = sortrows(T,cfg.data.row_id_column); b = sortrows(current,cfg.data.row_id_column);
assert(isequaln(a(:,cols),b(:,cols)), ...
    'The CSV and saved model training data differ. Retrain using the intended dataset before reporting.');
assert(numel(cfg.optimization.decisions)==2 && numel(cfg.optimization.constraints)==2, ...
    'This figure layout is for the implemented two-decision, two-constraint case.');
assert(numel(cfg.optimization.uncertain_inputs)==1 && strcmp(cfg.optimization.uncertain_inputs.distribution,'uniform'), ...
    'This report describes the implemented uniform uncertain input.');
inputs = {cfg.inputs.name}; outputs = {cfg.outputs.name};
[ok,dc] = ismember({cfg.optimization.decisions.input},inputs); assert(all(ok));
[ok,uc] = ismember(cfg.optimization.uncertain_inputs.input,inputs); assert(ok);
query = reshape(cfg.prediction.query.points,[],numel(inputs)); anchor = query(1,:); cfg.prediction.query.points = query;
% This call also checks names, transformations and the saved training definition.
evaluate_surrogate(cfg,cfg.optimization.groups(1),anchor,model);
if nargin < 2 || isempty(results)
    results = optimize_surrogate(configFile,model);
else
    expected = rmfield(cfg,'root');
    assert(reportCompatible(results.config,expected),'Supplied results use a different numerical configuration.');
    assert(strcmp(results.modelCreatedAt,model.createdAt),'Results use a different trained model.');
end
assert(numel(results.groups)==numel(cfg.optimization.groups),'Incomplete scenario results.');
parent = fullfile(resolvePath(root,cfg.files.results),'case_study_report');
if ~isfolder(parent), mkdir(parent); end
[~,token] = fileparts(tempname(parent));
reportDirectory = fullfile(parent,[datestr(now,'yyyymmdd_HHMMSS') '_' token]);
mkdir(reportDirectory);
writeText(fullfile(reportDirectory,'configuration_used.json'),jsonencode(rmfield(cfg,'root'),'PrettyPrint',true));
save(fullfile(reportDirectory,'report_results.mat'),'results','-v7.3');
% Presentation view only; optimization configuration and saved results remain v2.
[cfg,objectiveOrder,environmentAxis] = caseView(cfg);
inputDisplay=arrayfun(@(v)display_input(cfg,v.name),cfg.inputs);
inputLabels={inputDisplay.axis_label}; inputScales=[inputDisplay.scale];
objectiveNames = [{cfg.optimization.production.response} {cfg.optimization.environmental.response}];
ideal = [cfg.optimization.production.ideal cfg.optimization.environmental.ideal]';
aspiration = [cfg.optimization.production.aspiration cfg.optimization.environmental.aspiration]';
[~,oi] = ismember(objectiveNames,outputs);
preferences = table(string(objectiveNames(:)),string({cfg.outputs(oi).label})', ...
    string({cfg.outputs(oi).unit})',ideal,aspiration, ...
    'VariableNames',{'Response','FullName','Unit','Ideal','Aspiration'});
writetable(preferences,fullfile(reportDirectory,'preference_levels.csv'));
color = [0.06 0.34 0.25]; band = [0.55 0.76 0.64];
resolution = cfg.plots.resolution;
manifest = {}; summary = {}; fitRows = {}; details = {};
texRows = {'\begin{tabular}{lrrrrrrr}','\hline', ...
    'Group & $\alpha$ & Reuse & Production & $p_M$ & $p_I$ & $E$ & $\Phi$ \\', '\hline'};
for k = 1:numel(results.groups)
    item = caseItem(results.groups{k},cfg,objectiveOrder,environmentAxis); group = item.group;
    gi = find(cfg.groups.values==group,1); label = char(string(cfg.groups.labels{gi}));
    rows = T.(cfg.data.group_column)==group; X = T{rows,inputs};
    prefix = sprintf('group_%g',group);
    writetable(T(rows,:),fullfile(reportDirectory,[prefix '_training_data.csv']));
    f = newFigure([100 100 1000 460]); tiledlayout(f,1,2,'TileSpacing','compact');
    ax = nexttile; scatter3(ax,X(:,dc(1))*inputScales(dc(1)),X(:,dc(2))*inputScales(dc(2)),X(:,uc)*inputScales(uc),36,X(:,uc)*inputScales(uc),'filled');
    xlabel(ax,inputLabels{dc(1)},'Interpreter','none'); ylabel(ax,inputLabels{dc(2)},'Interpreter','none');
    zlabel(ax,inputLabels{uc},'Interpreter','none'); grid(ax,'on'); view(ax,40,22); colorbar(ax);
    title(ax,sprintf('%s | %d evaluated conditions',label,size(X,1)));
    ax = nexttile; scatter(ax,X(:,dc(1))*inputScales(dc(1)),X(:,dc(2))*inputScales(dc(2)),55,color,'filled');
    xlabel(ax,inputLabels{dc(1)},'Interpreter','none'); ylabel(ax,inputLabels{dc(2)},'Interpreter','none'); grid(ax,'on');
    title(ax,sprintf('%d distinct decision pairs',size(unique(X(:,dc),'rows'),1)));
    saveFigure(f,[prefix '_01_training_design']);

    % Main report: rows vary design variables, columns show process responses.
    responseNames = [{cfg.optimization.production.response} {cfg.optimization.constraints.response}];
    [~,ri] = ismember(responseNames,outputs);
    n = cfg.kriging_plots.points_per_curve;
    if isfield(cfg,'report_plots')
        varyNames=cellstr(string(cfg.report_plots.vary_inputs));
    else
        varyNames={cfg.optimization.decisions.input};
    end
    [found,varyColumns]=ismember(varyNames,inputs);
    assert(all(found) && all(ismember(varyColumns,dc)),'Main report slices must vary decision inputs.');
    f=newFigure([100 100 1250 360*numel(varyColumns)]);
    tiledlayout(f,numel(varyColumns),numel(ri),'TileSpacing','compact','Padding','compact');
    for v=1:numel(varyColumns),drawSlices(f,varyColumns(v),false);end
    sgtitle(f,{[label ' — conditional response to design decisions'], ...
        sprintf('%s fixed at %.4g %s; shading: %g%% pointwise %s GP interval', ...
        inputDisplay(uc).label,anchor(uc)*inputScales(uc),inputDisplay(uc).unit, ...
        100*cfg.prediction.coverage,cfg.prediction.uncertainty_type)},'Interpreter','none');
    saveFigure(f,[prefix '_02_kriging_slices']);
    if isfield(cfg,'report_plots') && cfg.report_plots.include_uncertain_slice
        f=newFigure([100 100 1250 400]);tiledlayout(f,1,numel(ri),'TileSpacing','compact');
        drawSlices(f,uc,true);
        sgtitle(f,[label ' — supplementary conditional plastic-fraction slice'],'Interpreter','none');
        saveFigure(f,[prefix '_07_plastic_slice']);
    end

    % Resubstitution diagnostics: never label these independent validation.
    pred = evaluate_surrogate(cfg,group,X,model);
    f = newFigure([100 100 1150 380]); tiledlayout(f,1,numel(ri),'TileSpacing','compact');
    for j = 1:numel(outputs)
        obs = T{rows,outputs{j}}; residual = pred.central(:,j)-obs;
        fitRows(end+1,:) = {group,outputs{j},sqrt(mean(residual.^2)),max(abs(residual)), ...
            mean(obs>=pred.lower(:,j) & obs<=pred.upper(:,j))}; %#ok<AGROW>
        modelGroup = find(model.groupValues==group,1);
        details(end+1,:) = fittedRow(model,modelGroup,j,group,outputs{j}); %#ok<AGROW>
    end
    for j = 1:numel(ri)
        ax = nexttile; obs = T{rows,outputs{ri(j)}}; fit = pred.central(:,ri(j));
        scatter(ax,obs,fit,22,color,'filled'); hold(ax,'on'); limits=[min([obs;fit]) max([obs;fit])];
        if limits(1)==limits(2), limits=limits+[-1 1]*max(1,abs(limits(1)))*0.01; end
        plot(ax,limits,limits,'k--'); xlim(ax,limits); ylim(ax,limits); axis(ax,'square'); grid(ax,'on');
        xlabel(ax,['Original-model value [' strrep(cfg.outputs(ri(j)).unit,'percent','%') ']']); ylabel(ax,['GP prediction [' strrep(cfg.outputs(ri(j)).unit,'percent','%') ']']); title(ax,cfg.outputs(ri(j)).label);
    end
    sgtitle(f,[label ' | training fit only; not independent validation']);
    saveFigure(f,[prefix '_03_training_fit']);

    f = newFigure([100 100 1050 440]); tiledlayout(f,1,2,'TileSpacing','compact');
    for j = 1:2
        ax = nexttile; plotMap(ax,item,item.probability(:,j)); caxis(ax,[0 1]);
        c = cfg.optimization.constraints(j); drawContour(ax,item,item.probability(:,j),c.maximum_probability);
        [~,idx] = ismember(c.response,outputs);
        event='>';if strcmp(c.failure_event,'less_than'),event='<';end
        title(ax,{cfg.outputs(idx).label,sprintf('P(%s %.4g %s) ≤ %.3g',event,c.threshold,strrep(cfg.outputs(idx).unit,'percent','%'),c.maximum_probability)},'Interpreter','none');
        selected(ax,item);
    end
    saveFigure(f,[prefix '_04_reliability']);

    f = newFigure([100 100 1250 400]); tiledlayout(f,1,3,'TileSpacing','compact');
    ax = nexttile; plotMap(ax,item,item.integrated_objectives(:,1));
    drawContour(ax,item,double(item.table.feasible),0.5);selected(ax,item);
    title(ax,['Integrated production [' cfg.outputs(oi(1)).unit ']'],'Interpreter','none');
    ax = nexttile; plotMap(ax,item,item.environmental_score);drawContour(ax,item,double(item.table.feasible),0.5);selected(ax,item);
    title(ax,'Environmental score E (feasible boundary in black)');
    ax = nexttile; hold(ax,'on'); feasible = item.table.feasible; front = item.table.pareto;
    scatter(ax,item.integrated_objectives(feasible,1),item.environmental_score(feasible),14,[0.65 0.75 0.7],'filled');
    ids=find(front);[~,order]=sort(item.integrated_objectives(ids,1));ids=ids(order);
    plot(ax,item.integrated_objectives(ids,1),item.environmental_score(ids),'-o','Color',color,'MarkerSize',3);
    if ~isempty(item.best_index)
        q=item.best_index;plot(ax,item.integrated_objectives(q,1),item.environmental_score(q),'p','MarkerSize',13,'MarkerFaceColor',[0.8 0.35 0.18],'Color','k');
    end
    xlabel(ax,['Mean production [' cfg.outputs(oi(1)).unit ']']);ylabel(ax,'Environmental score E');grid(ax,'on');title(ax,'Feasible candidates and grid Pareto front');
    sgtitle(f,[label ' | ' strrep(char(string(item.status)),'_',' ')],'Interpreter','none');
    saveFigure(f,[prefix '_05_objectives_pareto']);
    writetable(item.table,fullfile(reportDirectory,[prefix '_design_results.csv']));
    writetable(item.pareto_table,fullfile(reportDirectory,[prefix '_pareto.csv']));
    if ~isempty(item.best_index)
        q=item.best_index; gaps=[item.table.production_gap(q) item.environmental_gaps(q,:)];
        tied=item.environmental_ties(q,:); allTied=abs(gaps-item.table.compromise_score(q))<=cfg.optimization.controller_tolerance*max(1,abs(item.table.compromise_score(q)));
        f=newFigure([100 100 1250 480]); ax=axes(f);h=bar(ax,gaps,'FaceColor','flat');
        h.CData=repmat([0.48 0.66 0.58],numel(gaps),1);h.CData(1,:)=[0.25 0.43 0.60];
        ids=find(tied)+1;h.CData(ids,:)=repmat([0.78 0.34 0.18],numel(ids),1);
        yline(ax,1,'k--','Aspiration = 1');ax.XTick=1:numel(gaps);tickLabels=objectiveNames;tickLabels{1}=cfg.outputs(oi(1)).label;ax.XTickLabel=tickLabels;ax.TickLabelInterpreter='none';xtickangle(ax,45);
        ylabel(ax,'Normalized gap');grid(ax,'on');
        title(ax,{sprintf('%s | %s = %.4g; %s = %.4g',label,inputLabels{dc(1)},item.designs(q,1)*inputScales(dc(1)),inputLabels{dc(2)},item.designs(q,2)*inputScales(dc(2))), ...
            ['Environmental controller: ' char(item.table.environmental_controller(q))]},'Interpreter','none');
        saveFigure(f,[prefix '_06_selected_gaps']);
        selectedData=preferences;selectedData.IntegratedValue=item.integrated_objectives(q,:)';
        selectedData.NormalizedGap=gaps';selectedData.EnvironmentalController=[false;tied'];selectedData.OverallController=allTied';
        writetable(selectedData,fullfile(reportDirectory,[prefix '_selected_indicators.csv']));
        summary(end+1,:)={group,label,item.designs(q,1),item.designs(q,2),item.integrated_objectives(q,1), ...
            item.probability(q,1),item.probability(q,2),item.environmental_score(q),item.table.compromise_score(q), ...
            char(item.table.environmental_controller(q)),sum(feasible),height(item.table),sum(front), ...
            logical(item.table.numerical_review(q)),item.status}; %#ok<AGROW>
        texRows{end+1}=sprintf('%s & %.5g & %.5g & %.7g & %.5g & %.5g & %.5g & %.5g \\\\', ...
            texEscape(label),item.designs(q,:),item.integrated_objectives(q,1),item.probability(q,:),item.environmental_score(q),item.table.compromise_score(q)); %#ok<AGROW>
    else
        summary(end+1,:)={group,label,NaN,NaN,NaN,NaN,NaN,NaN,NaN,'',sum(feasible),height(item.table),sum(front),true,item.status}; %#ok<AGROW>
        texRows{end+1}=sprintf('%s & \\multicolumn{7}{l}{No compromise selected} \\\\',texEscape(label)); %#ok<AGROW>
    end
end
writetable(cell2table(summary,'VariableNames',{'Group','Scenario','Decision1','Decision2','Production', ...
    'FailureProbability1','FailureProbability2','EnvironmentalScore','CompromiseScore','EnvironmentalController', ...
    'FeasibleNodes','TotalNodes','ParetoNodes','NumericalReview','Status'}),fullfile(reportDirectory,'results_summary.csv'));
writetable(cell2table(fitRows,'VariableNames',{'Group','Response','TrainingRMSE','TrainingMaxAbsError','TrainingIntervalCoverage'}),fullfile(reportDirectory,'training_fit_diagnostics.csv'));
writetable(cell2table(details,'VariableNames',{'Group','Response','Constant','GP_Sigma_Standardized','GP_Sigma_TransformedUnits'}),fullfile(reportDirectory,'fitted_residual_parameters.csv'));
writetable(cell2table(manifest,'VariableNames',{'FigureStem','PNG','PDF'}),fullfile(reportDirectory,'figure_manifest.csv'));
texRows=[texRows {'\hline','\end{tabular}'}];writeText(fullfile(reportDirectory,'results_table.tex'),strjoin(texRows,newline));
writeText(fullfile(reportDirectory,'README_results.txt'),sprintf([ ...
    'These results belong to the saved configuration and trained model.\n' ...
    'objective_statistic = %s; reliability_mode = %s; GP uncertainty_type = %s.\n' ...
    'Figures 01: training coverage; 02: conditional uncertainty; 03: training fit only.\n' ...
    'Figures 04: separate failure probabilities; 05: objectives and Pareto front; 06: selected gaps.\n' ...
    'A black contour is omitted when its level is not crossed.\n' ...
    'A selected candidate flagged NumericalReview requires further numerical assessment.\n' ...
    'No feasible sampled node does not prove infeasibility throughout the continuous domain.\n' ...
    'Training errors and coverage are not independent validation metrics.\n'], ...
    cfg.optimization.objective_statistic,cfg.optimization.reliability_mode,cfg.prediction.uncertainty_type));
fprintf('Case-study figures and tables: %s\n',reportDirectory);

    function drawSlices(fig,column,isSupplement)
        x=linspace(cfg.inputs(column).lower,cfg.inputs(column).upper,n)';
        Xq=repmat(anchor,n,1);Xq(:,column)=x;
        pred=evaluate_surrogate(cfg,group,Xq,model,responseNames);
        fixed=setdiff(1:numel(inputs),column,'stable');
        span=[cfg.inputs.upper]-[cfg.inputs.lower];
        match=all(abs((X(:,fixed)-anchor(fixed))./span(fixed))<=cfg.kriging_plots.training_slice_relative_tolerance,2);
        observed=T{rows,responseNames};xd=x*inputScales(column);
        fixedParts=cell(1,numel(fixed));
        for h=1:numel(fixed)
            u=fixed(h);fixedParts{h}=sprintf('%s = %.4g %s',inputDisplay(u).label,anchor(u)*inputScales(u),inputDisplay(u).unit);
        end
        if ~isSupplement
            other=setdiff(dc,column);fixedParts={sprintf('%s = %.4g %s',inputDisplay(other).label,anchor(other)*inputScales(other),inputDisplay(other).unit)};
        end
        for j=1:numel(ri)
            ax=nexttile;hold(ax,'on');
            fill(ax,[xd;flipud(xd)],[pred.lower(:,j);flipud(pred.upper(:,j))],band,'EdgeColor','none','FaceAlpha',0.4,'DisplayName','Pointwise GP interval');
            plot(ax,xd,pred.central(:,j),'Color',color,'LineWidth',1.8,'DisplayName','GP mean');
            scatter(ax,X(match,column)*inputScales(column),observed(match,j),30,'MarkerEdgeColor',color,'MarkerFaceColor','w','DisplayName','Training evaluations');
            xlabel(ax,inputLabels{column},'Interpreter','none');
            ylabel(ax,sprintf('%s [%s]',cfg.outputs(ri(j)).label,strrep(cfg.outputs(ri(j)).unit,'percent','%')),'Interpreter','none');
            title(ax,strjoin(fixedParts,', '),'Interpreter','none','FontSize',9);grid(ax,'on');box(ax,'on');xlim(ax,[xd(1) xd(end)]);
            if j==1,legend(ax,'Location','best','FontSize',8);end
            source=array2table(Xq,'VariableNames',inputs);
            source.DisplayX=xd;source.Central=pred.central(:,j);source.PredictiveMean=pred.mean(:,j);
            source.StdDev=pred.sd(:,j);source.Lower=pred.lower(:,j);source.Upper=pred.upper(:,j);
            writetable(source,fullfile(reportDirectory,[prefix '_slice_' inputs{column} '_' responseNames{j} '.csv']));
        end
    end
    function saveFigure(fig,stem)
        png=fullfile(reportDirectory,[stem '.png']);pdf=fullfile(reportDirectory,[stem '.pdf']);
        exportgraphics(fig,png,'Resolution',resolution);exportgraphics(fig,pdf,'ContentType','vector');
        manifest(end+1,:)={stem,png,pdf}; close(fig);
    end
    function plotMap(ax,item,values)
        x=unique(item.designs(:,2))*inputScales(dc(2));y=unique(item.designs(:,1))*inputScales(dc(1));
        imagesc(ax,x,y,reshape(values,item.grid_shape));set(ax,'YDir','normal');colorbar(ax);
        xlabel(ax,inputLabels{dc(2)},'Interpreter','none');ylabel(ax,inputLabels{dc(1)},'Interpreter','none');hold(ax,'on');
    end
    function drawContour(ax,item,values,level)
        if min(values)<level && max(values)>level
            contour(ax,unique(item.designs(:,2))*inputScales(dc(2)),unique(item.designs(:,1))*inputScales(dc(1)),reshape(values,item.grid_shape),[level level],'k','LineWidth',1.3);
        end
    end
    function selected(ax,item)
        if ~isempty(item.best_index)
            q=item.best_index;plot(ax,item.designs(q,2)*inputScales(dc(2)),item.designs(q,1)*inputScales(dc(1)),'wp','MarkerSize',11,'MarkerFaceColor','k');
        end
    end
end
function f=newFigure(position)
f=figure('Color','w','Visible','off','Position',position);
end
function row=fittedRow(model,groupIndex,responseIndex,group,name)
m=model.models{groupIndex,responseIndex};sigma=0;if ~m.constant,sigma=m.gp.Sigma;end
row={group,name,m.constant,sigma,sigma*m.scale};
end
function p=resolvePath(root,p)
if ~(startsWith(p,filesep)||~isempty(regexp(p,'^[A-Za-z]:[\\/]','once'))),p=fullfile(root,p);end
end
function s=texEscape(s)
s=strrep(char(s),'_','\_');s=strrep(s,'&','\&');s=strrep(s,'%','\%');s=strrep(s,'#','\#');
end
function writeText(path,value)
fid=fopen(path,'w','n','UTF-8');assert(fid>=0,'Cannot write %s',path);cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
fprintf(fid,'%s\n',value);
end

function [c,order,environmentAxis]=caseView(c)
% Adapt schema-v2 results only for this two-decision paperboard report.
o=c.optimization;assert(strcmp(o.search.method,'grid'),'This report requires a Cartesian grid; use the generic plotter for LHS.');
prod=find(strcmp({o.objectives.response},'production_kg_h'));assert(isscalar(prod),'Paperboard production objective is required.');
environmentAxis=find(strcmp({o.pareto_axes.id},'environment'));assert(isscalar(environmentAxis),'An environment Pareto axis is required.');
[found,env]=ismember(cellstr(string(o.pareto_axes(environmentAxis).members)),{o.objectives.id});
assert(all(found) && numel(env)==18 && numel(o.objectives)==19,'This report expects the 18-indicator paperboard case.');
assert(strcmp(o.pareto_axes(environmentAxis).reduction,'max_gap'),'The report requires the maximum environmental gap.');
order=[prod env(:)'];c.optimization.production=o.objectives(prod);c.optimization.environmental=o.objectives(env);
c.optimization.uncertain_input=o.uncertain_inputs;
modes=unique({o.objectives.prediction});assert(numel(modes)==1,'Report prose requires a common objective prediction mode.');
c.optimization.objective_statistic=modes{1};
end
function item=caseItem(a,c,order,environmentAxis)
item=a;item.integrated_objectives=a.objective_values(:,order);
item.environmental_score=a.pareto_values(:,environmentAxis);item.environmental_gaps=a.gaps(:,order(2:end));
item.environmental_ties=abs(item.environmental_gaps-item.environmental_score)<=c.optimization.controller_tolerance*max(1,abs(item.environmental_score));
item.table.production_gap=a.gaps(:,order(1));item.table.environmental_controller=a.axis_controllers{environmentAxis};
x=unique(a.designs(:,2));y=unique(a.designs(:,1));[B,A]=meshgrid(x,y);
assert(isequal(a.designs,[A(:) B(:)]),'Report grid must have the configured Cartesian ordering.');item.grid_shape=size(A);
end

function same=reportCompatible(a,b)
for key={'display','plots','kriging_plots','report_plots'}
    if isfield(a,key{1}),a=rmfield(a,key{1});end
    if isfield(b,key{1}),b=rmfield(b,key{1});end
end
same=isequaln(orderfields(a),orderfields(b));
end

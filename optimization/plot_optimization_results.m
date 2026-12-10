function plot_optimization_results(configFile,results)
%PLOT_OPTIMIZATION_RESULTS Generic diagnostics, separate from computation.
% For more than two decisions, scatter panels are explicitly projections.
c=ouinternal.ou_config(configFile);o=c.optimization;
folder=results.output_directory;if ~isfolder(folder),mkdir(folder);end
for k=1:numel(results.groups)
    a=results.groups{k};label=c.groups.labels{find(c.groups.values==a.group,1)};
    prefix=sprintf('group_%g',a.group);nc=numel(o.constraints);nD=numel(o.decisions);dx=display_input(c,o.decisions(1).input);
    if nD>1,dy=display_input(c,o.decisions(2).input);end
    if nc>0
        f=figure('Color','w','Visible',c.plots.visible);tiledlayout('flow');
        for j=1:nc
            ax=nexttile;
            if nD==1
                scatter(ax,a.designs(:,1)*dx.scale,a.probability(:,j),12,[.08 .4 .28],'filled');
                yline(ax,o.constraints(j).maximum_probability,'k--');ylabel(ax,'Failure probability');
            else
                scatter(ax,a.designs(:,1)*dx.scale,a.designs(:,2)*dy.scale,18,a.probability(:,j),'filled');colorbar(ax);caxis(ax,[0 1]);
                ylabel(ax,dy.axis_label,'Interpreter','none');
            end
            xlabel(ax,dx.axis_label,'Interpreter','none');grid(ax,'on');
            title(ax,sprintf('%s | limit = %.4g',c.outputs(strcmp({c.outputs.name},o.constraints(j).response)).label,o.constraints(j).maximum_probability),'Interpreter','none');
        end
        note='';if nD>2,note=' | projection: other decision coordinates vary';end
        sgtitle([char(label) ' | separate reliability constraints' note],'Interpreter','none');saveFig(f,[prefix '_reliability']);
    end
    f=figure('Color','w','Visible',c.plots.visible);ax=axes(f);hold(ax,'on');m=size(a.pareto_values,2);
    if m==2
        scatter(ax,a.pareto_values(a.feasible,1),a.pareto_values(a.feasible,2),14,[.65 .75 .7],'filled');
        scatter(ax,a.pareto_values(a.pareto,1),a.pareto_values(a.pareto,2),32,[.05 .35 .25],'filled');
        xlabel(ax,[strrep(o.pareto_axes(1).id,'_',' ') ' (normalized)'],'Interpreter','none');ylabel(ax,[strrep(o.pareto_axes(2).id,'_',' ') ' (normalized)'],'Interpreter','none');
        if ~isempty(a.best_index),q=a.best_index;plot(ax,a.pareto_values(q,1),a.pareto_values(q,2),'rp','MarkerSize',13);end
    elseif m==1
        plot(ax,find(a.feasible),a.pareto_values(a.feasible,1),'o');xlabel(ax,'Candidate index');ylabel(ax,[strrep(o.pareto_axes.id,'_',' ') ' (normalized)'],'Interpreter','none');
    else
        ids=find(a.pareto);limit=min(numel(ids),c.plots.max_front_curves);
        if limit>0,ids=ids(unique(round(linspace(1,numel(ids),limit))));plot(ax,1:m,a.pareto_values(ids,:)','Color',[.45 .65 .55]);end
        ax.XTick=1:m;ax.XTickLabel=strrep({o.pareto_axes.id},'_',' ');ax.TickLabelInterpreter='none';xtickangle(ax,35);ylabel(ax,'Normalized Pareto coordinates (all minimized)');
        if ~isempty(a.best_index),plot(ax,1:m,a.pareto_values(a.best_index,:),'-o','Color',[.8 .3 .1],'LineWidth',2);end
    end
    title(ax,[char(label) ' | ' strrep(a.status,'_',' ')],'Interpreter','none');grid(ax,'on');saveFig(f,[prefix '_pareto']);
    if ~isempty(a.best_index)
        f=figure('Color','w','Visible',c.plots.visible);ax=axes(f);bar(ax,a.gaps(a.best_index,:),'FaceColor',[.1 .42 .3]);yline(ax,1,'k--','Aspiration');
        ax.XTick=1:numel(o.objectives);ax.XTickLabel=strrep({o.objectives.id},'_',' ');ax.TickLabelInterpreter='none';xtickangle(ax,45);ylabel(ax,'Normalized gap');grid(ax,'on');
        title(ax,{char(label),['Overall controller: ' char(a.overall_controller(a.best_index))]},'Interpreter','none');saveFig(f,[prefix '_selected_gaps']);
    end
end
    function saveFig(f,stem)
        if c.plots.save_png,exportgraphics(f,fullfile(folder,[stem '.png']),'Resolution',c.plots.resolution);end
        if strcmp(c.plots.visible,'off'),close(f);end
    end
end

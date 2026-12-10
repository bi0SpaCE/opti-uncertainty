function [manifest, slices] = plot_kriging_uncertainty(configFile)
%PLOT_KRIGING_UNCERTAINTY Display/save one-dimensional GP uncertainty slices.
% Called by run_evaluation('plots') when kriging_plots.enabled.
% Also callable independently: plot_kriging_uncertainty('path/to/config.json')
% With no arguments, use the config.json in this package's root directory.
% This plotting utility never fits models or changes optimization settings.
% All case-specific values and plotting options come from JSON.

packageFolder = fileparts(mfilename('fullpath'));
addpath(packageFolder);
if nargin < 1, configFile = fullfile(packageFolder,'..','config.json'); end
[ok,attr] = fileattrib(configFile); assert(ok,'Configuration file not found.');
configFile = attr.Name; root = fileparts(configFile);
cfg = validate_configuration(configFile);
assert(isfield(cfg,'kriging_plots'),'Add the kriging_plots section from the updated config.json.');
p = cfg.kriging_plots;
manifest = table(); slices = {};
if ~p.enabled, fprintf('Kriging plots are disabled in JSON.\n'); return; end
names = {cfg.inputs.name}; responses = {cfg.outputs.name};
varyNames = cellstr(string(p.vary_inputs)); selectedNames = cellstr(string(p.responses));
[found,varyColumns] = ismember(varyNames,names);
assert(all(found) && ~isempty(varyColumns) && numel(unique(varyColumns)) == numel(varyColumns), ...
    'Unknown, empty or repeated vary_inputs.');
[found,outputColumns] = ismember(selectedNames,responses);
assert(all(found) && ~isempty(outputColumns) && numel(unique(outputColumns)) == numel(outputColumns), ...
    'Unknown, empty or repeated plotting responses.');
assert(~isempty(p.groups) && all(ismember(p.groups,cfg.groups.values)) && ...
    numel(unique(p.groups)) == numel(p.groups),'Invalid plotting groups.');
anchors = p.anchor_points;
if isvector(anchors) && numel(anchors) == numel(names), anchors = reshape(anchors,1,[]); end
validateattributes(anchors,{'numeric'},{'2d','finite','real','nonempty'});
assert(size(anchors,2) == numel(names),'Each anchor must follow JSON input order.');
lower = [cfg.inputs.lower]; upper = [cfg.inputs.upper];
assert(all(all(anchors >= lower & anchors <= upper)),'Anchor exceeds the trained domain.');
validateattributes(p.points_per_curve,{'numeric'},{'scalar','integer','>=',2});
validateattributes(p.training_slice_relative_tolerance,{'numeric'},{'scalar','finite','nonnegative'});
validateattributes(p.resolution,{'numeric'},{'scalar','finite','positive'});
assert(ismember(p.curve_statistic,{'central','mean'}),'curve_statistic must be central or mean.');
assert(ismember(p.visible,{'on','off'}),'visible must be on or off.');
formats = cellstr(string(p.formats));
assert(all(ismember(formats,{'png','pdf','fig'})) && numel(unique(formats)) == numel(formats), ...
    'Supported unique formats: png, pdf, fig.');
style = p.style;
for field = {'line_color','band_color','training_color'}
    validateattributes(style.(field{1}),{'numeric'},{'vector','numel',3,'finite','>=',0,'<=',1});
end
validateattributes(style.band_alpha,{'numeric'},{'scalar','finite','>=',0,'<=',1});
validateattributes([style.line_width style.marker_size style.font_size],{'numeric'},{'vector','finite','positive'});
validateattributes(style.figure_size,{'numeric'},{'vector','numel',2,'finite','positive'});

% Read the saved training table, not a possibly edited current CSV.
saved = load(resolvePath(root,cfg.files.model));
assert(isfield(saved,'surrogate'),'Saved MAT must contain surrogate.');
model = saved.surrogate; training = table();
if p.show_training_points && isfield(saved,'trainingData')
    training = saved.trainingData;
    assert(istable(training) && all(ismember([names selectedNames(:)' {cfg.data.group_column}], ...
        training.Properties.VariableNames)), 'Saved training table lacks required plotting columns.');
end
folder = resolvePath(root,p.output_directory);
if ~isfolder(folder), mkdir(folder); end
rows = {}; index = 0;
for g = 1:numel(p.groups)
    group = p.groups(g);
    groupIndex = find(cfg.groups.values == group);
    groupLabel = string(cfg.groups.labels(groupIndex));
    for anchorIndex = 1:size(anchors,1)
        anchor = anchors(anchorIndex,:);
        for v = 1:numel(varyColumns)
            column = varyColumns(v);
            xDisplay=display_input(cfg,names{column});
            x = linspace(lower(column),upper(column),p.points_per_curve)';
            X = repmat(anchor,numel(x),1); X(:,column) = x;
            P = evaluate_surrogate(cfg,group,X,model,selectedNames);
            fixed = setdiff(1:numel(names),column,'stable');
            % Format scalar name/value pairs independently. compose interprets
            % numeric row-vector columns as separate format arguments.
            fixedParts = cell(1,numel(fixed));
            for fixedIndex = 1:numel(fixed)
                inputColumn = fixed(fixedIndex);
                inputDisplay=display_input(cfg,names{inputColumn});
                fixedParts{fixedIndex} = sprintf('%s = %.6g', ...
                    inputDisplay.label,anchor(inputColumn)*inputDisplay.scale);
                fixedParts{fixedIndex}=[fixedParts{fixedIndex} ' ' inputDisplay.unit];
            end
            fixedText = strjoin(fixedParts,', ');
            mask = false(height(training),1);
            if ~isempty(training)
                Xt = training{:,names};
                distance = abs((Xt(:,fixed)-anchor(fixed))./(upper(fixed)-lower(fixed)));
                mask = training{:,cfg.data.group_column} == group & ...
                    all(distance <= p.training_slice_relative_tolerance,2);
            end
            for j = 1:numel(selectedNames)
                index = index+1; response = cfg.outputs(outputColumns(j));
                isLog = strcmp(response.transform,'natural_log');
                if strcmp(p.curve_statistic,'mean')
                    curve = P.mean(:,j); curveLabel = 'Conditional mean';
                else
                    curve = P.central(:,j); curveLabel = 'GP mean';
                    if isLog, curveLabel = 'Conditional median'; end
                end
                intervalLabel = sprintf('%g%% pointwise %s interval',100*P.coverage,P.uncertainty_type);
                figureName = sprintf('%s | %s | varying %s',response.label,char(groupLabel),xDisplay.label);
                fig = figure('Color','w','Visible',p.visible,'Name',figureName,'NumberTitle','off');
                fig.Position(3:4) = style.figure_size(:)';
                ax = axes('Parent',fig); hold(ax,'on');
                fill(ax,xDisplay.scale*[x;flipud(x)],[P.lower(:,j);flipud(P.upper(:,j))],style.band_color(:)', ...
                    'FaceAlpha',style.band_alpha,'EdgeColor','none','DisplayName',intervalLabel);
                plot(ax,x*xDisplay.scale,curve,'Color',style.line_color(:)','LineWidth',style.line_width, ...
                    'DisplayName',curveLabel);
                if any(mask)
                    plot(ax,training{mask,names{column}}*xDisplay.scale,training{mask,response.name},'o', ...
                        'LineStyle','none','Color',style.training_color(:)', ...
                        'MarkerFaceColor','w','MarkerSize',style.marker_size, ...
                        'DisplayName','Training evaluations on this slice');
                    trainingNote = sprintf('%d training evaluations on this slice',sum(mask));
                elseif ~p.show_training_points
                    trainingNote = 'Training markers disabled';
                elseif isempty(training)
                    trainingNote = 'No training table stored in the model file';
                else
                    trainingNote = 'No training evaluations on this exact slice';
                end
                title(ax,{sprintf('%s | %s',response.label,char(groupLabel)), ...
                    char(fixedText),trainingNote},'Interpreter','none');
                xlabel(ax,xDisplay.axis_label,'Interpreter','none');
                ylabel(ax,sprintf('%s [%s]',response.label,strrep(response.unit,'percent','%')),'Interpreter','none');
                set(ax,'FontSize',style.font_size,'Box','on'); grid(ax,'on');
                xlim(ax,xDisplay.scale*[lower(column) upper(column)]); legend(ax,'Location','best','Interpreter','none');
                drawnow;
                base = fullfile(folder,sprintf('group_%g_anchor_%d_%s_%s', ...
                    group,anchorIndex,names{column},response.name));
                paths = struct('png','','pdf','','fig','','curve_csv','','training_csv','');
                for f = 1:numel(formats)
                    format = formats{f}; paths.(format) = [base '.' format];
                    switch format
                        case 'png', exportgraphics(ax,paths.png,'Resolution',p.resolution);
                        case 'pdf', exportgraphics(ax,paths.pdf,'ContentType','vector');
                        case 'fig', savefig(fig,paths.fig);
                    end
                end
                data = array2table(X,'VariableNames',names);
                data.GP_central = P.central(:,j); data.GP_mean = P.mean(:,j);
                data.GP_sd = P.sd(:,j); data.GP_lower = P.lower(:,j); data.GP_upper = P.upper(:,j);
                if p.save_csv
                    paths.curve_csv = [base '_curve.csv']; writetable(data,paths.curve_csv);
                    if ~isempty(training)
                        paths.training_csv = [base '_training.csv'];
                        % Empty table with headers explicitly records an empty slice.
                        writetable(training(mask,:),paths.training_csv);
                    end
                end
                slices{index,1} = struct('group',group,'anchor',anchor,'varied_input',names{column}, ...
                    'response',response.name,'unit',response.unit,'coverage',P.coverage, ...
                    'uncertainty_type',P.uncertainty_type,'curve_statistic',p.curve_statistic, ...
                    'data',data,'training_count',sum(mask),'files',paths); %#ok<AGROW>
                rows(index,:) = {group,anchorIndex,names{column},response.name,sum(mask), ...
                    paths.png,paths.pdf,paths.fig,paths.curve_csv,paths.training_csv}; %#ok<AGROW>
                % Hidden batch figures are closed after export to release memory.
                if strcmp(p.visible,'off'), close(fig); end
            end
        end
    end
end
manifest = cell2table(rows,'VariableNames',{'Group','Anchor','VariedInput','Response', ...
    'TrainingPoints','PNG','PDF','FIG','CurveCSV','TrainingCSV'});
writetable(manifest,fullfile(folder,'plot_manifest.csv'));
config = rmfield(cfg,'root');
fid = fopen(fullfile(folder,'configuration_used.json'),'w','n','UTF-8');
assert(fid >= 0,'Cannot write the plotting configuration snapshot.');
cleanup = onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid,'%s\n',jsonencode(config,'PrettyPrint',true));
fprintf('Created %d Kriging uncertainty plots in %s\n',height(manifest),folder);
fprintf('Bands are pointwise conditional intervals, not simultaneous bands or input-averaged variability.\n');
end

function p = resolvePath(root,p)
if ~(startsWith(p,filesep) || ~isempty(regexp(p,'^[A-Za-z]:[\\/]','once'))), p = fullfile(root,p); end
end

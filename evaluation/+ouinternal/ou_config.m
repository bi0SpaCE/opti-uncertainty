function cfg = ou_config(file)
% Struct inputs are trusted internal configurations; validate public edits
% explicitly with validate_configuration. File inputs are always validated.
if isstruct(file)
    cfg = file;
    assert(isfield(cfg,'root'), 'In-memory configuration requires root.');
    return
end
[ok,a] = fileattrib(file); assert(ok,'Configuration not found: %s',file);
cfg = jsondecode(fileread(a.Name)); cfg.root = fileparts(a.Name);
for key = {'inputs','outputs'}
    cfg.(key{1}) = ou_objects(cfg.(key{1}));
end
for key = {'decisions','uncertain_inputs','fixed_inputs','objectives','constraints','pareto_axes'}
    cfg.optimization.(key{1}) = ou_objects(cfg.optimization.(key{1}));
    if isempty(cfg.optimization.(key{1}))
        if strcmp(key{1},'constraints')
            cfg.optimization.constraints=struct('id',{},'response',{},'failure_event',{},'threshold',{},'maximum_probability',{});
        elseif ismember(key{1},{'uncertain_inputs','fixed_inputs','decisions'})
            cfg.optimization.(key{1})=struct('input',{});
        end
    end
end
cfg.groups.values = cfg.groups.values(:)';
if isvector(cfg.prediction.query.points) && numel(cfg.prediction.query.points)==numel(cfg.inputs)
    cfg.prediction.query.points = reshape(cfg.prediction.query.points,1,[]);
end
if isvector(cfg.assessment.decisions) && numel(cfg.assessment.decisions)==numel(cfg.optimization.decisions)
    cfg.assessment.decisions = reshape(cfg.assessment.decisions,1,[]);
end
ouinternal.ou_validate(cfg);
end

function s = ou_objects(s)
% jsondecode may return cells when object entries have different fields.
if isempty(s), s = struct([]); return; end
if iscell(s)
    keys = {};
    for k=1:numel(s), assert(isstruct(s{k}),'Expected JSON objects.'); keys=union(keys,fieldnames(s{k})); end
    for k=1:numel(s)
        for j=1:numel(keys)
            if ~isfield(s{k},keys{j}), s{k}.(keys{j})=[]; end
        end
        s{k}=orderfields(s{k},keys);
    end
    s=[s{:}];
end
assert(isstruct(s),'Expected a list of JSON objects.'); s=s(:)';
end

function d = display_input(cfg,name)
%DISPLAY_INPUT Presentation-only names/units; never changes model coordinates.
idx=find(strcmp({cfg.inputs.name},name),1);assert(~isempty(idx),'Unknown input.');
d.label=strrep(name,'_',' ');d.label(1)=upper(d.label(1));
d.unit=cfg.inputs(idx).unit;d.scale=1;
if isfield(cfg,'display') && isfield(cfg.display,'inputs')
    entries=cfg.display.inputs;ix=find(strcmp({entries.input},name),1);
    if ~isempty(ix),d.label=entries(ix).label;d.unit=entries(ix).unit;d.scale=entries(ix).scale;end
end
validateattributes(d.scale,{'numeric'},{'scalar','finite','positive'});
d.axis_label=sprintf('%s [%s]',d.label,d.unit);
end

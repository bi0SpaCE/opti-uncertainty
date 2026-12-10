function p = ou_path(root,p)
if ~(startsWith(p,filesep) || ~isempty(regexp(p,'^[A-Za-z]:[\\/]','once')))
    p=fullfile(root,p);
end
end

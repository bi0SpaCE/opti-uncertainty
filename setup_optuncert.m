function paths = setup_optuncert()
%SETUP_OPTUNCERT Configure all three stages and return absolute resource paths.
root=fileparts(mfilename('fullpath'));
addpath(root,fullfile(root,'train'),fullfile(root,'evaluation'), ...
    fullfile(root,'optimization'),fullfile(root,'evaluation','tests'));
paths.root=root;
paths.config=fullfile(root,'config.json');
paths.syntheticConfig=fullfile(root,'evaluation','tests','config','config_synthetic.json');
paths.jointConfig=fullfile(root,'evaluation','tests','config','config_synthetic_joint.json');
paths.artifacts=fullfile(root,'train','artifacts');
paths.evaluationResults=fullfile(root,'evaluation','results');
paths.results=fullfile(root,'optimization','results');
entryPoints={'train_surrogate','evaluate_surrogate','optimize_surrogate', ...
    'run_training','run_evaluation','run_optimization'};
stages={'train','evaluation','optimization','train','evaluation','optimization'};
for k=1:numel(entryPoints)
    expected=fullfile(root,stages{k},[entryPoints{k} '.m']);
    assert(strcmp(which(entryPoints{k}),expected), ...
        'Another %s shadows this repository. Use its root as Current Folder and remove old code folders from the MATLAB path.',entryPoints{k});
end
end

function [surrogate,report] = run_training(configFile)
%RUN_TRAINING Train the default paperboard case or a supplied configuration.
root=fileparts(fileparts(mfilename('fullpath')));addpath(root);paths=setup_optuncert;
if nargin<1,configFile=paths.config;end
[surrogate,report]=train_surrogate(configFile);
end

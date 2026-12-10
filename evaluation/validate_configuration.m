function cfg = validate_configuration(configFile)
%VALIDATE_CONFIGURATION Read and validate schema v2 without fitting a model.
% The returned struct has an absolute root and may be passed to evaluators.
cfg = ouinternal.ou_config(configFile);
ouinternal.ou_validate(cfg);
end

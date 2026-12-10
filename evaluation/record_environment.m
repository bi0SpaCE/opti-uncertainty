function info = record_environment(outputFile)
%RECORD_ENVIRONMENT Record actual local versions rather than inferred versions.
info.recordedAt=datestr(now,'yyyy-mm-dd HH:MM:SS');
info.matlabVersion=version;info.release=version('-release');
info.platform=computer;info.products=ver;
info.hasStatisticsToolbox=exist('fitrgp','file')~=0 && exist('betainv','file')~=0;
if nargin>0
    folder=fileparts(outputFile);if ~isempty(folder) && ~isfolder(folder),mkdir(folder);end
    fid=fopen(outputFile,'w','n','UTF-8');assert(fid>=0,'Cannot write environment record.');
    cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
    fprintf(fid,'%s\n',jsonencode(info,'PrettyPrint',true));
end
end

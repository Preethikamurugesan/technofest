function app = launchApp()
%LAUNCHAPP Launch the MATLAB App Designer-compatible screening prototype.
root = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'config'));
app = retinal.RetinalScreeningWorkflowApp(defaultConfig());
end

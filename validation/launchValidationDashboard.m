function app = launchValidationDashboard(dashboard)
%LAUNCHVALIDATIONDASHBOARD Open the developer/clinical validation dashboard.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src')));
if nargin < 1, dashboard = retinal.buildValidationDashboard(); end
app = ValidationDashboardApp(dashboard);
end

function comparison = compareTelemedicineScenarios(scenarios)
%COMPARETELEMEDICINESCENARIOS Compare district staffing and infrastructure plans.
if nargin < 1, scenarios = retinal.defaultTelemedicineScenarios(); end
results = repmat(retinal.simulateTelemedicine(scenarios(1)), numel(scenarios), 1);
for index = 1:numel(scenarios)
    results(index) = retinal.simulateTelemedicine(scenarios(index));
end
comparison = struct('scenarios', {results}, 'targetAnnualPatients', 100000, ...
    'selectionRule', "choose the lowest-cost scenario meeting throughput and utilization targets after operational validation");
end

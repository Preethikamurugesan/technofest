function modelName = buildTelemedicineModel(outputName)
%BUILDTELEMEDICINEMODEL Create a district telemedicine capacity model.
if nargin < 1, outputName = "district_telemedicine_workflow"; end
modelName = char(outputName);
new_system(modelName);
open_system(modelName);
blocks = { ...
    {'simulink/Sources/Constant', 'Patients', [30 80 140 120]}, ...
    {'simulink/Math Operations/Gain', 'Fundus Acquisition', [180 80 310 120]}, ...
    {'simulink/Math Operations/Gain', 'Quality Failure Recapture', [350 80 500 120]}, ...
    {'simulink/Math Operations/Gain', 'Network Upload', [540 80 670 120]}, ...
    {'simulink/Math Operations/Gain', 'AI Processing', [710 80 830 120]}, ...
    {'simulink/Math Operations/Gain', 'Ophthalmologist Queue', [870 80 1030 120]}, ...
    {'simulink/Math Operations/Gain', 'Clinical Review', [1070 80 1190 120]}, ...
    {'simulink/Sinks/Scope', 'Referral', [1230 80 1350 120]}};
for index = 1:numel(blocks)
    add_block(blocks{index}{1}, [modelName '/' blocks{index}{2}], 'Position', blocks{index}{3});
end
set_param([modelName '/Patients'], 'Value', '100000/300/8');
set_param([modelName '/Fundus Acquisition'], 'Gain', '1/120');
set_param([modelName '/Quality Failure Recapture'], 'Gain', '0.90');
set_param([modelName '/Network Upload'], 'Gain', '1/20');
set_param([modelName '/AI Processing'], 'Gain', '8*3600/8');
set_param([modelName '/Ophthalmologist Queue'], 'Gain', '1');
set_param([modelName '/Clinical Review'], 'Gain', '8*3600/120');
for index = 1:numel(blocks)-1
    add_line(modelName, [blocks{index}{2} '/1'], [blocks{index + 1}{2} '/1']);
end
set_param(modelName, 'StopTime', '2400');
save_system(modelName, [modelName '.slx']);
end

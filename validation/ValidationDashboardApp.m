classdef ValidationDashboardApp < handle
    %VALIDATIONDASHBOARDAPP Developer and clinical validation dashboard view.
    properties (Access = private)
        Figure
        Content
    end

    methods
        function app = ValidationDashboardApp(dashboard)
            if nargin < 1, dashboard = retinal.buildValidationDashboard(); end
            app.Figure = uifigure('Name', 'Retinal Validation Dashboard', ...
                'Position', [120 80 1180 760], 'Color', [0.969 0.980 0.976]);
            grid = uigridlayout(app.Figure, [4 1], 'RowHeight', {62, 48, '1x', 48}, ...
                'Padding', [24 20 24 20], 'RowSpacing', 12);
            uilabel(grid, 'Text', 'Developer / Clinical Validation', 'FontSize', 25, ...
                'FontWeight', 'bold', 'FontColor', [0.027 0.369 0.259]);
            meta = uilabel(grid, 'Text', "Model: " + dashboard.modelVersion + ...
                "   Dataset: " + dashboard.datasetVersion + ...
                "   Evaluation date: " + string(dashboard.evaluationDate), ...
                'FontSize', 14, 'FontColor', [0.20 0.28 0.24]);
            meta.Layout.Row = 2;
            app.Content = uitextarea(grid, 'Editable', 'off', 'FontSize', 14, ...
                'Value', app.formatDashboard(dashboard));
            app.Content.Layout.Row = 3;
            note = uilabel(grid, 'Text', dashboard.status, 'FontColor', [0.86 0.21 0.28]);
            note.Layout.Row = 4;
        end

        function delete(app)
            if ~isempty(app.Figure) && isvalid(app.Figure), delete(app.Figure); end
        end
    end

    methods (Access = private)
        function lines = formatDashboard(~, dashboard)
            lines = ["INTERNAL LOCKED TEST"; formatPanel(dashboard.internalTest); ...
                ""; "EXTERNAL VALIDATION"; formatPanel(dashboard.externalValidation); ...
                ""; "IMAGE-QUALITY STRATIFICATION"; formatQuality(dashboard.imageQualityStratification)];
        end
    end
end

function lines = formatQuality(strata)
if isempty(fieldnames(strata))
    lines = "not measured";
else
    lines = string(jsonencode(strata));
end
end

function lines = formatPanel(panel)
lines = strings(0, 1);
fields = ["sensitivity", "specificity", "rocAuc", "f1", ...
    "quadraticWeightedKappa", "calibration", "confusionMatrix", "perClassPerformance"];
for field = fields
    value = panel.(field);
    if isstruct(value) && isfield(value, 'status')
        text = value.status;
    elseif isnumeric(value)
        text = string(value);
    else
        text = string(value);
    end
    lines(end + 1) = field + ": " + text;
end
end

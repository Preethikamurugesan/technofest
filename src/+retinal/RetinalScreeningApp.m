classdef RetinalScreeningApp < handle
    %RETINALSCREENINGAPP App Designer-compatible prototype UI shell.
    properties (Access = private)
        Figure
        HeaderTitle
        HeaderSubtitle
        ImageAxes
        GradCAMAxes
        OverlayAxes
        StatusLabel
        ReportArea
        CurrentResult
        Config
    end

    methods
        function app = RetinalScreeningApp(config)
            if nargin < 1, config = defaultConfig(); end
            app.Config = config;
            app.buildUI();
        end

        function delete(app)
            if ~isempty(app.Figure) && isvalid(app.Figure), delete(app.Figure); end
        end
    end

    methods (Access = private)
        function buildUI(app)
            palette = [0.969 0.980 0.976; 0.027 0.369 0.259; 0.031 0.498 0.357; ...
                0.086 0.639 0.290; 0.961 0.620 0.043; 0.863 0.208 0.278; 0.145 0.384 0.922];
            app.Figure = uifigure('Name', 'Retinal AI-Assisted Screening', ...
                'Position', [100 100 1180 760], 'Color', palette(1, :));
            outer = uigridlayout(app.Figure, [3 1], 'RowHeight', {74, '1x', 34}, ...
                'Padding', [0 0 0 0], 'RowSpacing', 0);
            header = uipanel(outer, 'BorderType', 'none', 'BackgroundColor', palette(2, :));
            header.Layout.Row = 1;
            headerGrid = uigridlayout(header, [2 2], 'RowHeight', {36, 24}, ...
                'ColumnWidth', {'1x', 220}, 'Padding', [24 8 24 6]);
            app.HeaderTitle = uilabel(headerGrid, 'Text', 'Retinal screening', ...
                'FontSize', 22, 'FontWeight', 'bold', 'FontColor', [1 1 1]);
            app.HeaderTitle.Layout.Row = 1;
            app.HeaderTitle.Layout.Column = 1;
            app.StatusLabel = uilabel(headerGrid, 'Text', 'Ready for image acquisition', ...
                'HorizontalAlignment', 'right', 'FontColor', [0.90 1 0.95], 'FontWeight', 'bold');
            app.StatusLabel.Layout.Row = [1 2];
            app.StatusLabel.Layout.Column = 2;
            app.HeaderSubtitle = uilabel(headerGrid, 'Text', 'AI-assisted assessment for ophthalmologist review', ...
                'FontColor', [0.78 0.92 0.86]);
            app.HeaderSubtitle.Layout.Row = 2;
            app.HeaderSubtitle.Layout.Column = 1;
            body = uigridlayout(outer, [1 2], 'ColumnWidth', {'1.3x', '0.9x'}, ...
                'Padding', [22 18 22 12], 'ColumnSpacing', 18, 'BackgroundColor', palette(1, :));
            left = uipanel(body, 'BorderType', 'none', 'BackgroundColor', palette(1, :));
            left.Layout.Column = 1;
            leftGrid = uigridlayout(left, [2 3], 'RowHeight', {30, '1x'}, ...
                'ColumnWidth', {'1x', '1x', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 10, 'RowSpacing', 8);
            loadButton = uibutton(leftGrid, 'Text', 'Load fundus image', ...
                'ButtonPushedFcn', @(~, ~) app.loadImage(), 'FontWeight', 'bold', ...
                'FontColor', [1 1 1], 'BackgroundColor', palette(3, :));
            loadButton.Layout.Row = 1;
            loadButton.Layout.Column = 1;
            helper = uilabel(leftGrid, 'Text', 'Review image quality and evidence before clinical decision-making.', ...
                'FontColor', [0.20 0.28 0.25]);
            helper.Layout.Row = 1;
            helper.Layout.Column = [2 3];
            app.ImageAxes = uiaxes(leftGrid);
            app.ImageAxes.Layout.Row = 2;
            app.ImageAxes.Layout.Column = 1;
            title(app.ImageAxes, 'Original image');
            app.GradCAMAxes = uiaxes(leftGrid);
            app.GradCAMAxes.Layout.Row = 2;
            app.GradCAMAxes.Layout.Column = 2;
            title(app.GradCAMAxes, 'Grad-CAM');
            app.OverlayAxes = uiaxes(leftGrid);
            app.OverlayAxes.Layout.Row = 2;
            app.OverlayAxes.Layout.Column = 3;
            title(app.OverlayAxes, 'Evidence overlay');
            reportPanel = uipanel(body, 'Title', 'AI-assisted assessment', ...
                'FontWeight', 'bold', 'ForegroundColor', palette(2, :), ...
                'BackgroundColor', [1 1 1]);
            reportPanel.Layout.Column = 2;
            reportGrid = uigridlayout(reportPanel, [1 1], 'Padding', [16 12 16 12]);
            app.ReportArea = uitextarea(reportGrid, 'Editable', 'off', ...
                'FontSize', 14, 'FontColor', [0.12 0.18 0.15], 'BackgroundColor', [1 1 1]);
            footer = uilabel(outer, 'Text', 'AI output supports review and is not a diagnosis. Ophthalmologist remains the final clinical decision-maker.', ...
                'HorizontalAlignment', 'center', 'FontColor', [0.24 0.31 0.27], 'BackgroundColor', palette(1, :));
            footer.Layout.Row = 3;
        end

        function loadImage(app)
            [name, folder] = uigetfile({'*.jpg;*.jpeg;*.png;*.tif', 'Fundus images'}, 'Select fundus image');
            if isequal(name, 0), return; end
            image = imread(fullfile(folder, name));
            patient = struct('id', "local-review", 'sourceFile', string(name));
            app.CurrentResult = retinal.screenImage(image, patient, app.Config);
            imshow(image, 'Parent', app.ImageAxes);
            if app.CurrentResult.explanation.gradCAM.available
                imshow(app.CurrentResult.explanation.gradCAM.map, 'Parent', app.GradCAMAxes);
                imshow(app.CurrentResult.explanation.gradCAM.overlay, 'Parent', app.OverlayAxes);
            else
                cla(app.GradCAMAxes);
                cla(app.OverlayAxes);
                title(app.GradCAMAxes, 'Grad-CAM unavailable');
                title(app.OverlayAxes, 'Overlay unavailable');
            end
            app.StatusLabel.Text = char(app.CurrentResult.decisionState);
            if app.CurrentResult.workingQuality.status == "GREEN"
                app.StatusLabel.FontColor = [0.75 1 0.82];
            elseif app.CurrentResult.workingQuality.status == "AMBER"
                app.StatusLabel.FontColor = [1 0.86 0.45];
            else
                app.StatusLabel.FontColor = [1 0.76 0.78];
            end
            app.ReportArea.Value = app.formatReport(app.CurrentResult);
        end

        function lines = formatReport(~, result)
            lines = ["AI Screening Result"; ...
                "AI-Assisted Assessment"; ...
                "Decision: " + result.decisionState; ...
                "Severity suggestion: " + result.grading.label; ...
                result.report.referableLabel; ...
                "Confidence: " + sprintf('%.1f%%', 100 * result.grading.confidence); ...
                "AI confidence is not clinical certainty."; ...
                "Clinical Review Required: " + string(result.grading.reviewRequired); ...
                ""; result.report.disclaimer; ...
                ""; "Clinical evidence: " + result.explanation.clinicalEvidence; ...
                "Lesion summary: " + lesionCounts(result.explanation.lesionSummary)];
        end
    end
end

function text = lesionCounts(summary)
parts = strings(0, 1);
for index = 1:numel(summary)
    if summary(index).count > 0
        parts(end + 1) = summary(index).type + ": " + string(summary(index).count) + ...
            " (confidence " + sprintf('%.1f%%', 100 * summary(index).confidence) + ", " + ...
            summary(index).anatomicalRegion + ")";
    end
end
if isempty(parts), text = "none detected"; else, text = join(parts, "; "); end
end

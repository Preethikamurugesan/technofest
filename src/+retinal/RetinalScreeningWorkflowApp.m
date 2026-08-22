classdef RetinalScreeningWorkflowApp < handle
    %RETINALSCREENINGWORKFLOWAPP Ten-screen clinician workflow prototype.
    properties (Access = private)
        Figure
        Tabs
        Config
        CurrentImage
        CaptureQuality
        CurrentResult
        Screening
        Identity
        Components = struct()
    end

    methods
        function app = RetinalScreeningWorkflowApp(config)
            if nargin < 1, config = defaultConfig(); end
            app.Config = config;
            app.Screening = struct('id', "SCR-001", 'patientId', "PSEUDO-001", ...
                'age', "", 'sex', "Not specified", 'eye', "Both", ...
                'diabetesDuration', "", 'location', "");
            app.buildUI();
        end

        function delete(app)
            if ~isempty(app.Figure) && isvalid(app.Figure), delete(app.Figure); end
        end
    end

    methods (Access = private)
        function buildUI(app)
            colors = app.colors();
            app.Figure = uifigure('Name', 'Retinal Screening Platform', ...
                'Position', [80 60 1260 820], 'Color', colors.background);
            root = uigridlayout(app.Figure, [2 1], 'RowHeight', {72, '1x'}, ...
                'Padding', [0 0 0 0], 'RowSpacing', 0);
            header = uipanel(root, 'BorderType', 'none', 'BackgroundColor', colors.dark);
            headerGrid = uigridlayout(header, [2 3], 'RowHeight', {36 24}, ...
                'ColumnWidth', {'1x', 260, 210}, 'Padding', [24 8 24 6]);
            uilabel(headerGrid, 'Text', 'RETINAL / SCREENING', 'FontSize', 22, ...
                'FontWeight', 'bold', 'FontColor', [1 1 1]);
            uilabel(headerGrid, 'Text', 'District telemedicine workspace', ...
                'FontColor', [0.78 0.92 0.86]);
            uilabel(headerGrid, 'Text', 'SYSTEM ONLINE  |  SYNCED', ...
                'HorizontalAlignment', 'right', 'FontWeight', 'bold', ...
                'FontColor', [0.75 1 0.82]);
            app.Tabs = uitabgroup(root, 'TabLocation', 'top');
            app.Tabs.SelectionChangedFcn = @(~, ~) app.onScreenChanged();
            app.createLogin(colors);
            app.createDashboard(colors);
            app.createNewScreening(colors);
            app.createCapture(colors);
            app.createProcessing(colors);
            app.createResult(colors);
            app.createExplainability(colors);
            app.createReview(colors);
            app.createReport(colors);
            app.createAnalytics(colors);
        end

        function createLogin(app, colors)
            tab = uitab(app.Tabs, 'Title', '1  Login');
            grid = uigridlayout(tab, [8 2], 'RowHeight', {80, 36, 36, 36, 48, 34, 34, '1x'}, ...
                'ColumnWidth', {230, 360}, 'Padding', [80 48 80 30], 'RowSpacing', 12);
            uilabel(grid, 'Text', 'Secure clinical access', 'FontSize', 26, 'FontWeight', 'bold', 'FontColor', colors.dark);
            uilabel(grid, 'Text', 'RETINAL / SCREENING', 'FontSize', 16, 'FontWeight', 'bold', 'FontColor', colors.primary);
            uilabel(grid, 'Text', 'Username / employee ID');
            app.Components.username = uieditfield(grid, 'Placeholder', 'Enter employee ID');
            uilabel(grid, 'Text', 'Password');
            app.Components.password = uieditfield(grid, 'text', 'Placeholder', 'Enter password');
            uilabel(grid, 'Text', 'MFA code (where applicable)');
            app.Components.mfa = uieditfield(grid, 'Placeholder', '6-digit code');
            button = uibutton(grid, 'Text', 'Sign in with organizational SSO', 'ButtonPushedFcn', @(~, ~) app.signIn(), ...
                'FontWeight', 'bold', 'FontColor', [1 1 1], 'BackgroundColor', colors.primary);
            button.Layout.Column = 2;
            uilabel(grid, 'Text', 'System status: Online  |  Identity service: Available', 'FontColor', colors.success);
            uilabel(grid, 'Text', 'Authentication is handled by OAuth 2.0 / OpenID Connect. Passwords are never processed by this app.', 'FontColor', [0.30 0.36 0.33]);
        end

        function createDashboard(app, colors)
            tab = uitab(app.Tabs, 'Title', '2  Dashboard');
            grid = uigridlayout(tab, [4 4], 'RowHeight', {60, 110, 110, '1x'}, 'ColumnWidth', {'1x','1x','1x','1x'}, 'Padding', [24 24 24 24], 'RowSpacing', 16, 'ColumnSpacing', 16);
            title = uilabel(grid, 'Text', 'Today at a glance', 'FontSize', 26, 'FontWeight', 'bold', 'FontColor', colors.dark);
            title.Layout.Column = [1 3];
            action = uibutton(grid, 'Text', 'Start new screening', 'ButtonPushedFcn', @(~, ~) app.selectTab(3), 'FontColor', [1 1 1], 'BackgroundColor', colors.primary, 'FontWeight', 'bold');
            action.Layout.Column = 4;
            app.dashboardMetric(grid, 2, 1, 'TODAY''S SCREENINGS', '0', colors.primary);
            app.dashboardMetric(grid, 2, 2, 'PENDING REVIEWS', '0', colors.warning);
            app.dashboardMetric(grid, 2, 3, 'REFERABLE CASES', '0', colors.danger);
            app.dashboardMetric(grid, 2, 4, 'UNGRADABLE IMAGES', '0', colors.info);
            app.dashboardMetric(grid, 3, 1, 'AVG PROCESSING TIME', '< 30 sec', colors.dark);
            app.dashboardMetric(grid, 3, 2, 'CURRENT QUEUE', '0', colors.dark);
            app.dashboardMetric(grid, 3, 3, 'NETWORK STATUS', 'Online', colors.success);
            app.dashboardMetric(grid, 3, 4, 'SYNC STATUS', 'Synced', colors.success);
            note = uilabel(grid, 'Text', 'Operational overview  |  Last updated: just now', 'FontColor', [0.30 0.36 0.33]);
            note.Layout.Row = 4;
            note.Layout.Column = [1 4];
        end

        function createNewScreening(app, colors)
            tab = uitab(app.Tabs, 'Title', '3  New Screening');
            grid = uigridlayout(tab, [8 4], 'RowHeight', {60, 36, 36, 36, 36, 36, 48, '1x'}, 'ColumnWidth', {180, 260, 180, 260}, 'Padding', [40 28 40 24], 'RowSpacing', 12, 'ColumnSpacing', 12);
            heading = uilabel(grid, 'Text', 'New screening', 'FontSize', 26, 'FontWeight', 'bold', 'FontColor', colors.dark);
            heading.Layout.Column = [1 3];
            next = uibutton(grid, 'Text', 'Continue to capture', 'ButtonPushedFcn', @(~, ~) app.saveScreeningAndCapture(), 'FontColor', [1 1 1], 'BackgroundColor', colors.primary, 'FontWeight', 'bold');
            next.Layout.Column = 4;
            uilabel(grid, 'Text', 'Screening ID'); app.Components.screeningId = uieditfield(grid, 'Value', app.Screening.id); 
            uilabel(grid, 'Text', 'Pseudonymous patient ID'); app.Components.patientId = uieditfield(grid, 'Value', app.Screening.patientId);
            uilabel(grid, 'Text', 'Age'); app.Components.age = uieditfield(grid, 'text', 'Placeholder', 'Optional');
            uilabel(grid, 'Text', 'Sex'); app.Components.sex = uidropdown(grid, 'Items', {'Not specified','Female','Male','Intersex'});
            uilabel(grid, 'Text', 'Eye'); app.Components.eye = uidropdown(grid, 'Items', {'Both','Right','Left'});
            uilabel(grid, 'Text', 'Diabetes duration'); app.Components.diabetes = uieditfield(grid, 'text', 'Placeholder', 'Optional, years');
            uilabel(grid, 'Text', 'Screening location'); app.Components.location = uieditfield(grid, 'Placeholder', 'District / clinic');
            privacy = uilabel(grid, 'Text', 'Use pseudonymous IDs only. Do not enter names, addresses, or other unnecessary identifiers.', 'FontColor', colors.info);
            privacy.Layout.Row = 7; privacy.Layout.Column = [1 4];
        end

        function createCapture(app, colors)
            tab = uitab(app.Tabs, 'Title', '4  Image Capture');
            grid = uigridlayout(tab, [3 3], 'RowHeight', {58, '1x', 90}, 'ColumnWidth', {'1x','1x','1x'}, 'Padding', [24 20 24 20], 'ColumnSpacing', 14);
            heading = uilabel(grid, 'Text', 'Image capture and quality', 'FontSize', 26, 'FontWeight', 'bold', 'FontColor', colors.dark); heading.Layout.Column = [1 2];
            load = uibutton(grid, 'Text', 'Load fundus image', 'ButtonPushedFcn', @(~, ~) app.loadImage(), 'FontColor', [1 1 1], 'BackgroundColor', colors.primary, 'FontWeight', 'bold'); load.Layout.Column = 3;
            app.Components.captureAxes = uiaxes(grid); app.Components.captureAxes.Layout.Row = 2; app.Components.captureAxes.Layout.Column = [1 2]; title(app.Components.captureAxes, 'Fundus image preview');
            panel = uipanel(grid, 'Title', 'Quality assessment', 'BackgroundColor', [1 1 1]); panel.Layout.Row = 2; panel.Layout.Column = 3;
            app.Components.qualityText = uitextarea(panel, 'Editable', 'off', 'Value', {'Quality score: --', 'Focus: --', 'Illumination: --', 'Field of view: --', 'Status: --'}, 'FontSize', 15);
            guidance = uilabel(grid, 'Text', 'Capture guidance: center the retina, maintain focus, reduce motion, improve illumination, and avoid glare.', 'FontColor', [0.28 0.34 0.31]); guidance.Layout.Row = 3; guidance.Layout.Column = [1 2];
            app.Components.captureContinue = uibutton(grid, 'Text', 'Continue to AI processing', 'ButtonPushedFcn', @(~, ~) app.continueFromCapture(), 'FontColor', [1 1 1], 'BackgroundColor', colors.primary, 'FontWeight', 'bold');
            app.Components.captureContinue.Layout.Row = 3;
            app.Components.captureContinue.Layout.Column = 3;
        end

        function createProcessing(app, colors)
            tab = uitab(app.Tabs, 'Title', '5  AI Processing');
            grid = uigridlayout(tab, [8 2], 'RowHeight', {70, 36, 36, 36, 36, 36, 50, '1x'}, 'ColumnWidth', {320, 420}, 'Padding', [80 36 80 30], 'RowSpacing', 8);
            heading = uilabel(grid, 'Text', 'AI-assisted processing', 'FontSize', 26, 'FontWeight', 'bold', 'FontColor', colors.dark); heading.Layout.Column = [1 2];
            app.Components.processingText = uilabel(grid, 'Text', 'Ready to process', 'FontWeight', 'bold', 'FontColor', colors.primary); app.Components.processingText.Layout.Column = 2;
            stages = {'Image quality', 'Enhancement', 'Retinal structures', 'Lesion detection', 'DR grading', 'Explainability'};
            for index = 1:numel(stages)
                label = uilabel(grid, 'Text', ['○  ' stages{index}], 'FontSize', 16, 'FontColor', [0.30 0.36 0.33]); label.Layout.Row = index + 1; label.Layout.Column = 1; app.Components.(['stage' num2str(index)]) = label;
            end
            run = uibutton(grid, 'Text', 'Run screening pipeline', 'ButtonPushedFcn', @(~, ~) app.runPipeline(), 'FontColor', [1 1 1], 'BackgroundColor', colors.primary, 'FontWeight', 'bold'); run.Layout.Row = 7; run.Layout.Column = 2;
        end

        function createResult(app, colors)
            tab = uitab(app.Tabs, 'Title', '6  AI Result');
            grid = uigridlayout(tab, [6 2], 'RowHeight', {70, 44, 44, 44, 100, '1x'}, 'ColumnWidth', {260, 500}, 'Padding', [80 36 80 30], 'RowSpacing', 12);
            heading = uilabel(grid, 'Text', 'AI Screening Result', 'FontSize', 26, 'FontWeight', 'bold', 'FontColor', colors.dark); heading.Layout.Column = [1 2];
            uilabel(grid, 'Text', 'DR level'); app.Components.resultLevel = uilabel(grid, 'Text', '--', 'FontSize', 18, 'FontWeight', 'bold', 'FontColor', colors.primary);
            uilabel(grid, 'Text', 'Referable DR'); app.Components.resultReferable = uilabel(grid, 'Text', '--', 'FontSize', 18, 'FontWeight', 'bold', 'FontColor', colors.danger);
            uilabel(grid, 'Text', 'AI confidence'); app.Components.resultConfidence = uilabel(grid, 'Text', '--', 'FontSize', 18, 'FontWeight', 'bold', 'FontColor', colors.info);
            uilabel(grid, 'Text', 'Image quality'); app.Components.resultQuality = uilabel(grid, 'Text', '--', 'FontSize', 18, 'FontWeight', 'bold', 'FontColor', colors.dark);
            app.Components.resultLesions = uitextarea(grid, 'Editable', 'off', 'Value', {'Lesion evidence: --'}); app.Components.resultLesions.Layout.Row = 5; app.Components.resultLesions.Layout.Column = [1 2];
            note = uilabel(grid, 'Text', 'AI-assisted assessment only. Clinical review is required before final decision.', 'FontColor', colors.info); note.Layout.Row = 6; note.Layout.Column = [1 2];
        end

        function createExplainability(app, colors)
            tab = uitab(app.Tabs, 'Title', '7  Explainability');
            grid = uigridlayout(tab, [3 3], 'RowHeight', {56, '1x', 120}, 'ColumnWidth', {'1x','1x','1x'}, 'Padding', [24 20 24 20], 'ColumnSpacing', 14);
            heading = uilabel(grid, 'Text', 'Explainability and evidence', 'FontSize', 26, 'FontWeight', 'bold', 'FontColor', colors.dark); heading.Layout.Column = [1 3];
            app.Components.originalAxes = uiaxes(grid); app.Components.originalAxes.Layout.Row = 2; app.Components.originalAxes.Layout.Column = 1; title(app.Components.originalAxes, 'Original');
            app.Components.gradCAMAxes = uiaxes(grid); app.Components.gradCAMAxes.Layout.Row = 2; app.Components.gradCAMAxes.Layout.Column = 2; title(app.Components.gradCAMAxes, 'Grad-CAM');
            app.Components.overlayAxes = uiaxes(grid); app.Components.overlayAxes.Layout.Row = 2; app.Components.overlayAxes.Layout.Column = 3; title(app.Components.overlayAxes, 'Lesion overlay');
            app.Components.explanationText = uitextarea(grid, 'Editable', 'off', 'Value', {'Detected lesions: --', 'Clinical evidence: --', 'AI confidence: --', 'Confidence is not clinical certainty.'}); app.Components.explanationText.Layout.Row = 3; app.Components.explanationText.Layout.Column = [1 3];
        end

        function createReview(app, colors)
            tab = uitab(app.Tabs, 'Title', '8  Ophthalmologist Review');
            grid = uigridlayout(tab, [6 2], 'RowHeight', {60, 44, 44, 90, 44, '1x'}, 'ColumnWidth', {250, 400}, 'Padding', [80 30 80 30], 'RowSpacing', 12);
            heading = uilabel(grid, 'Text', 'Ophthalmologist review', 'FontSize', 26, 'FontWeight', 'bold', 'FontColor', colors.dark); heading.Layout.Column = [1 2];
            accept = uibutton(grid, 'Text', 'Accept AI grade', 'ButtonPushedFcn', @(~, ~) app.recordReview('AI ACCEPT'), 'BackgroundColor', colors.success, 'FontColor', [1 1 1], 'FontWeight', 'bold'); accept.Layout.Row = 2; accept.Layout.Column = 1;
            modify = uibutton(grid, 'Text', 'Change grade', 'ButtonPushedFcn', @(~, ~) app.recordReview('AI MODIFY'), 'BackgroundColor', colors.primary, 'FontColor', [1 1 1], 'FontWeight', 'bold'); modify.Layout.Row = 2; modify.Layout.Column = 2;
            ungradable = uibutton(grid, 'Text', 'Mark ungradable', 'ButtonPushedFcn', @(~, ~) app.markUngradable(), 'BackgroundColor', colors.danger, 'FontColor', [1 1 1], 'FontWeight', 'bold'); ungradable.Layout.Row = 3; ungradable.Layout.Column = 1;
            app.Components.reviewGrade = uidropdown(grid, 'Items', {'0 - No DR','1 - Mild NPDR','2 - Moderate NPDR','3 - Severe NPDR','4 - PDR'}); app.Components.reviewGrade.Layout.Row = 3; app.Components.reviewGrade.Layout.Column = 2;
            uilabel(grid, 'Text', 'Clinical comment'); app.Components.reviewComment = uitextarea(grid, 'Placeholder', 'Required for modify or ungradable decisions'); app.Components.reviewComment.Layout.Row = 4; app.Components.reviewComment.Layout.Column = [1 2];
            finalize = uibutton(grid, 'Text', 'Finalize report', 'ButtonPushedFcn', @(~, ~) app.finalizeReview(), 'BackgroundColor', colors.dark, 'FontColor', [1 1 1], 'FontWeight', 'bold'); finalize.Layout.Row = 5; finalize.Layout.Column = 2;
        end

        function createReport(app, colors)
            tab = uitab(app.Tabs, 'Title', '9  Report');
            grid = uigridlayout(tab, [2 2], 'RowHeight', {60, '1x'}, 'ColumnWidth', {'1x', 220}, 'Padding', [40 30 40 30]);
            uilabel(grid, 'Text', 'Final screening report', 'FontSize', 26, 'FontWeight', 'bold', 'FontColor', colors.dark);
            returnButton = uibutton(grid, 'Text', 'Return to dashboard', 'ButtonPushedFcn', @(~, ~) app.returnToDashboard(), 'BackgroundColor', colors.dark, 'FontColor', [1 1 1], 'FontWeight', 'bold');
            returnButton.Layout.Column = 2;
            app.Components.reportText = uitextarea(grid, 'Editable', 'off', 'FontSize', 14, 'Value', {'Run a screening to generate a report.'});
            app.Components.reportText.Layout.Row = 2;
            app.Components.reportText.Layout.Column = [1 2];
        end

        function createAnalytics(app, colors)
            tab = uitab(app.Tabs, 'Title', '10  Analytics');
            grid = uigridlayout(tab, [4 4], 'RowHeight', {60, 110, 110, '1x'}, 'ColumnWidth', {'1x','1x','1x','1x'}, 'Padding', [24 24 24 24], 'RowSpacing', 16, 'ColumnSpacing', 16);
            title = uilabel(grid, 'Text', 'Service analytics', 'FontSize', 26, 'FontWeight', 'bold', 'FontColor', colors.dark); title.Layout.Column = [1 4];
            app.dashboardMetric(grid, 2, 1, 'TOTAL SCREENED', '0', colors.primary);
            app.dashboardMetric(grid, 2, 2, 'REFERABLE %', '--', colors.danger);
            app.dashboardMetric(grid, 2, 3, 'UNGRADABLE %', '--', colors.warning);
            app.dashboardMetric(grid, 2, 4, 'AVG PROCESSING TIME', '--', colors.info);
            app.dashboardMetric(grid, 3, 1, 'REVIEW WORKLOAD', '0 pending', colors.dark);
            app.dashboardMetric(grid, 3, 2, 'MODEL PERFORMANCE', 'Not measured', colors.dark);
            app.dashboardMetric(grid, 3, 3, 'QUEUE LENGTH', '0', colors.dark);
            app.dashboardMetric(grid, 3, 4, 'NETWORK / SYNC', 'Online / Synced', colors.success);
        end

        function dashboardMetric(app, grid, row, column, label, value, color)
            panel = uipanel(grid, 'BorderType', 'line', 'BackgroundColor', [1 1 1]); panel.Layout.Row = row; panel.Layout.Column = column;
            inner = uigridlayout(panel, [2 1], 'RowHeight', {34, 44}, 'Padding', [14 10 14 8]);
            uilabel(inner, 'Text', label, 'FontSize', 11, 'FontWeight', 'bold', 'FontColor', [0.30 0.36 0.33]);
            uilabel(inner, 'Text', value, 'FontSize', 22, 'FontWeight', 'bold', 'FontColor', color);
        end

        function signIn(app)
            callback = app.Config.security.oidcLoginCallback;
            if ~isa(callback, 'function_handle')
                uialert(app.Figure, 'Connect the organizational OAuth 2.0 / OpenID Connect provider before signing in.', 'Authentication unavailable');
                return;
            end
            try
                app.Identity = callback();
                retinal.authorizeRequest(app.Identity, "RUN_SCREENING");
                app.selectTab(2);
            catch exception
                uialert(app.Figure, exception.message, 'Sign-in denied');
            end
        end

        function saveScreeningAndCapture(app)
            names = fieldnames(app.Components);
            if any(strcmp(names, 'screeningId')), app.Screening.id = string(app.Components.screeningId.Value); end
            if any(strcmp(names, 'patientId')), app.Screening.patientId = string(app.Components.patientId.Value); end
            if any(strcmp(names, 'age')), app.Screening.age = string(app.Components.age.Value); end
            if any(strcmp(names, 'sex')), app.Screening.sex = string(app.Components.sex.Value); end
            if any(strcmp(names, 'eye')), app.Screening.eye = string(app.Components.eye.Value); end
            if any(strcmp(names, 'diabetes')), app.Screening.diabetesDuration = string(app.Components.diabetes.Value); end
            if any(strcmp(names, 'location')), app.Screening.location = string(app.Components.location.Value); end
            app.selectTab(4);
        end

        function loadImage(app)
            [name, folder] = uigetfile({'*.jpg;*.jpeg;*.png;*.tif', 'Fundus images'}, 'Select fundus image');
            if isequal(name, 0), return; end
            app.CurrentImage = imread(fullfile(folder, name));
            imshow(app.CurrentImage, 'Parent', app.Components.captureAxes);
            app.CaptureQuality = retinal.assessQuality(app.CurrentImage, app.Config);
            q = app.CaptureQuality;
            app.Components.qualityText.Value = {['Quality score: ' num2str(q.qualityScore, '%.1f') '/100'], ['Focus: ' num2str(q.focusScore, '%.1f')], ['Illumination: ' num2str(q.illuminationScore, '%.1f')], ['Field of view: ' num2str(q.fieldOfViewScore, '%.1f')], ['Status: ' char(q.status)], char(q.feedback)};
            app.Components.captureContinue.Enable = 'on';
        end

        function continueFromCapture(app)
            if isempty(app.CurrentImage), return; end
            if isempty(app.CaptureQuality) || app.CaptureQuality.status == "RED"
                app.Components.qualityText.Value{end + 1} = 'Image ungradable. Please recapture.';
                return;
            end
            app.selectTab(5);
            app.runPipeline();
        end

        function runPipeline(app)
            if isempty(app.CurrentImage), app.selectTab(4); return; end
            app.CurrentResult = retinal.screenImage(app.CurrentImage, app.Screening, app.Config);
            for index = 1:6
                app.Components.(['stage' num2str(index)]).Text = ['✓  ' strrep(app.Components.(['stage' num2str(index)]).Text(3:end), '○  ', '')];
                app.Components.(['stage' num2str(index)]).FontColor = [0.086 0.639 0.290];
            end
            app.Components.processingText.Text = 'Complete - review available';
            app.updateResults();
            app.selectTab(6);
        end

        function updateResults(app)
            result = app.CurrentResult;
            app.Components.resultLevel.Text = char(result.grading.label);
            app.Components.resultReferable.Text = char(result.report.referableLabel);
            app.Components.resultConfidence.Text = char(result.explanation.calibration.display);
            app.Components.resultQuality.Text = [char(result.workingQuality.status) '  ' num2str(result.workingQuality.qualityScore, '%.1f') '/100'];
            app.Components.resultLesions.Value = app.lesionLines(result);
            imshow(app.CurrentImage, 'Parent', app.Components.originalAxes);
            if result.explanation.gradCAM.available
                imshow(result.explanation.gradCAM.map, 'Parent', app.Components.gradCAMAxes);
                imshow(result.explanation.gradCAM.overlay, 'Parent', app.Components.overlayAxes);
            else
                title(app.Components.gradCAMAxes, 'Grad-CAM unavailable');
                title(app.Components.overlayAxes, 'Overlay unavailable');
            end
            app.Components.explanationText.Value = [app.lesionLines(result); "Clinical evidence: " + result.explanation.clinicalEvidence; result.explanation.calibration.display; result.explanation.calibration.disclaimer];
            app.Components.reportText.Value = app.reportLines(result);
        end

        function lines = lesionLines(~, result)
            lines = strings(0, 1);
            for index = 1:numel(result.explanation.lesionSummary)
                item = result.explanation.lesionSummary(index);
                if item.count > 0
                    lines(end + 1) = item.type + ": " + string(item.count) + " | confidence " + sprintf('%.1f%%', 100 * item.confidence) + " | " + item.anatomicalRegion;
                end
            end
            if isempty(lines), lines = "Lesion evidence: no candidates detected"; end
        end

        function lines = reportLines(app, result)
            lines = ["AI Screening Result"; "Screening ID: " + app.Screening.id; "Eye: " + app.Screening.eye; ...
                "Image quality: " + string(result.workingQuality.qualityScore) + "/100 (" + result.workingQuality.status + ")"; ...
                "AI grade: " + result.grading.label; result.report.referableLabel; ...
                "AI confidence: " + result.explanation.calibration.display; ...
                "Ophthalmologist final grade: " + finalGrade(result); ...
                "Referral recommendation: " + result.report.referralRecommendation; ...
                "Model version: " + result.audit.pipelineVersion; "Timestamp: " + string(result.audit.completedAt); ...
                ""; result.report.disclaimer];
        end

        function label = finalGrade(~, result)
            if isfield(result.grading, 'finalLabel')
                label = result.grading.finalLabel;
            else
                label = "pending clinical review";
            end
        end

        function recordReview(app, decision)
            if isempty(app.CurrentResult), return; end
            reason = strjoin(string(app.Components.reviewComment.Value), ' ');
            if strlength(reason) == 0, reason = "Clinician review recorded."; end
            if decision == "AI MODIFY"
                selectedGrade = sscanf(app.Components.reviewGrade.Value, '%d');
                app.CurrentResult = retinal.applyOverride(app.CurrentResult, selectedGrade, "ophthalmologist", reason);
            else
                app.CurrentResult = retinal.recordReviewDecision(app.CurrentResult, decision, "ophthalmologist", reason);
                app.CurrentResult.grading.finalLevel = app.CurrentResult.grading.level;
                app.CurrentResult.grading.finalLabel = app.CurrentResult.grading.label;
                app.CurrentResult.grading.finalReferable = app.CurrentResult.grading.referable;
                app.CurrentResult.report.finalGrade = app.CurrentResult.grading.finalLabel;
            end
            app.updateResults();
        end

        function markUngradable(app)
            if isempty(app.CurrentResult), return; end
            reason = strjoin(string(app.Components.reviewComment.Value), ' ');
            if strlength(reason) == 0, reason = "Image cannot be clinically graded."; end
            app.CurrentResult = retinal.markUngradable(app.CurrentResult, "ophthalmologist", reason);
            app.updateResults();
        end

        function finalizeReview(app)
            if isempty(app.CurrentResult), return; end
            app.selectTab(9);
            app.Components.reportText.Value = app.reportLines(app.CurrentResult);
        end

        function returnToDashboard(app)
            app.selectTab(2);
        end

        function selectTab(app, number)
            titles = {'1  Login', '2  Dashboard', '3  New Screening', '4  Image Capture', ...
                '5  AI Processing', '6  AI Result', '7  Explainability', ...
                '8  Ophthalmologist Review', '9  Report', '10  Analytics'};
            target = find(strcmp({app.Tabs.Children.Title}, titles{number}), 1);
            if ~isempty(target), app.Tabs.SelectedTab = app.Tabs.Children(target); end
        end

        function onScreenChanged(~)
        end

        function colors = colors(~)
            colors.background = [247 250 249] / 255;
            colors.dark = [7 94 66] / 255;
            colors.primary = [8 127 91] / 255;
            colors.success = [22 163 74] / 255;
            colors.warning = [245 158 11] / 255;
            colors.danger = [220 53 69] / 255;
            colors.info = [37 99 235] / 255;
        end
    end
end

# Retinal Screening UI Design

## Visual system

The MATLAB App Designer prototype follows a 60:30:10 composition:

- **60% background:** `#F7FAF9`, a quiet working canvas for image review.
- **30% structure:** `#075E42`, used for the header and primary navigation hierarchy.
- **10% action/accent:** `#087F5B`, with semantic accents `#16A34A` success, `#F59E0B` warning, `#DC3545` danger, and `#2563EB` information.

The interface uses large readable labels, high contrast, short action text, and persistent non-diagnostic language. GREEN, AMBER, and RED quality states are reinforced with text, not color alone.

## Layout

The desktop workflow is intentionally direct:

1. Load a fundus image.
2. Compare original image, Grad-CAM, and evidence overlay.
3. Read the AI-assisted assessment, quality state, lesion evidence, and confidence.
4. Complete clinical review outside the automated screening service.

The UI is a presentation boundary. Image processing, inference, explainability, and audit logic remain in `src/+retinal` services.

## Workflow screens

The prototype provides ten navigable screens: Login, Dashboard, New Screening, Image Capture, AI Processing, AI Result, Explainability, Ophthalmologist Review, Report, and Analytics. The shortest routine path is New Screening -> Image Capture -> AI Processing -> AI Result -> Explainability -> Ophthalmologist Review -> Report.

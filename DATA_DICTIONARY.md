# Data Dictionary

| Entity/field | Meaning |
|---|---|
| `screening_id` | Unique screening identifier. |
| `pseudonymous_id` | Patient identifier without direct identity. |
| `image_id` | Unique uploaded image identifier. |
| `quality_score` | Image quality score from 0 to 100. |
| `quality_status` | GREEN, AMBER, or RED. |
| `ai_grade` | DR grade 0 through 4. |
| `referable_dr` | Boolean derived from grade >= 2. |
| `confidence` | Calibrated AI probability; not clinical certainty. |
| `model_version` | Exact model release used for prediction. |
| `preprocessing_version` | Exact preprocessing release used for prediction. |
| `lesion_type` | Detected lesion category. |
| `review decision` | AI ACCEPT, AI MODIFY, IMAGE UNGRADABLE, or CLINICAL OVERRIDE. |
| `audit old/new value` | Immutable before/after values for reviewed changes. |

# Model Card

## Intended use

Research and prototype telemedicine screening support for diabetic retinopathy review. AI output is not a diagnosis; ophthalmologists make final clinical decisions.

## Model identity

Every released model requires a model ID, version, SHA-256 checksum, training/validation/test datasets, training date, and approval status. Production versions are activated and rolled back explicitly.

## Data

APTOS is primary for five-class grading. IDRiD supports lesions and explainability. DRIVE supports vessels. Messidor-2 is external validation only.

## Evaluation

Use locked patient-level test sets. Report sensitivity, specificity, AUC, PR-AUC, F1, kappa, calibration, confusion matrix, quality strata, and external validation. No performance claim is valid without measured results.

## Limitations

Current baseline components are research prototypes and require representative data, clinical validation, calibration, subgroup analysis, security review, and regulatory assessment before deployment.

# MATLAB backend integration

The deployable entry point is `retinal.runBackendOperationJson(operation, payloadJson)`.

Supported operations are `quality`, `structures`, `lesions`, `grade`, and `simulation`. Payloads use JSON and require `image_path` for image operations. The caller must restrict paths to the backend’s private image storage.

`quality`, `structures`, and `lesions` run research baselines and explicitly return `is_validated_model: false` / `experimental: true`. The `grade` operation fails with `retinal:ModelUnavailable` until `config.models.classificationNetwork` is a trained model and `classificationValidated` is only set after recorded locked-test validation.

## Deployment choices

For development, use the Python `MatlabEngineClient` adapter to call the JSON entry point. Set `MATLAB_SOURCE_ROOT` to this repository root. For deployment, package the entry point with MATLAB Compiler SDK or publish it through MATLAB Production Server. Put the service URL into `MATLAB_SERVICE_URL` and set `MATLAB_MODE=service` in the Python backend only after it checks model validation and model checksums.

Run the MATLAB regression suite from the repository root:

```matlab
addpath(genpath('src')); addpath('config'); results = runtests('tests/testPipeline.m')
```

## Train the research classifier

1. Download APTOS yourself and keep it outside the repository.
2. Create a reproducible manifest:

```matlab
manifest = retinal.createAptosManifest('D:\datasets\aptos\train_images', ...
    'D:\datasets\aptos\train.csv', 'D:\datasets\aptos\aptos_manifest.csv');
```

3. Train the research model and save it outside source control:

```matlab
trained = retinal.trainDRClassifier(manifest, 'D:\models\dr_efficientnetb0.mat');
```

4. Mark an internal-test manifest as `locked=true`, then run
`retinal.evaluateDRClassifier(lockedManifest, trained)`. Repeat on a separate
Messidor-2 external-test manifest. A trained model remains unvalidated until
these results and clinical review are documented.

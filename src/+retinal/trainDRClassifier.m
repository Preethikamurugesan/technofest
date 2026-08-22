function trained = trainDRClassifier(manifest, modelOutputPath, options)
%TRAINDRCLASSIFIER Train a five-class APTOS EfficientNet research model.
% Training does not constitute clinical validation.
if nargin < 3, options = struct(); end
if ~istable(manifest), error('retinal:ManifestTableRequired', 'manifest must be a table.'); end
required = ["imagePath", "label", "split"];
if ~all(ismember(required, string(manifest.Properties.VariableNames))), error('retinal:TrainingManifestSchema', 'Manifest needs imagePath, label, and split.'); end
if exist('efficientnetb0', 'file') ~= 2 || exist('trainNetwork', 'file') ~= 2, error('retinal:DeepLearningToolboxRequired', 'EfficientNet and Deep Learning Toolbox are required.'); end
if any(~ismember(double(manifest.label), 0:4)), error('retinal:FiveClassLabelsRequired', 'Labels must be 0:4.'); end
trainRows = string(manifest.split) == "train"; validationRows = string(manifest.split) == "validation";
if ~any(trainRows) || ~any(validationRows), error('retinal:TrainingSplitRequired', 'Training and validation splits are required.'); end
if any(~isfile(manifest.imagePath(trainRows | validationRows))), error('retinal:TrainingImageMissing', 'A training or validation image path is missing.'); end
classes = categorical(string(0:4));
trainStore = imageDatastore(manifest.imagePath(trainRows), Labels=categorical(string(manifest.label(trainRows)), string(0:4)));
validationStore = imageDatastore(manifest.imagePath(validationRows), Labels=categorical(string(manifest.label(validationRows)), string(0:4)));
network = efficientnetb0; graph = layerGraph(network); [learnableLayer, classLayer] = findLayersToReplace(graph);
graph = replaceLayer(graph, learnableLayer.Name, fullyConnectedLayer(5, Name="dr_five_class_fc", WeightLearnRateFactor=10, BiasLearnRateFactor=10));
counts = countcats(trainStore.Labels); classWeights = median(counts) ./ max(counts, 1);
graph = replaceLayer(graph, classLayer.Name, classificationLayer(Name="dr_five_class_output", Classes=classes, ClassWeights=classWeights));
inputSize = network.Layers(1).InputSize; augmenter = imageDataAugmenter(RandXReflection=true, RandRotation=[-12 12], RandXTranslation=[-10 10], RandYTranslation=[-10 10], RandScale=[0.9 1.1]);
trainAugmented = augmentedImageDatastore(inputSize(1:2), trainStore, DataAugmentation=augmenter); validationAugmented = augmentedImageDatastore(inputSize(1:2), validationStore);
epochs = getOption(options, 'maxEpochs', 12); miniBatch = getOption(options, 'miniBatchSize', 16); learnRate = getOption(options, 'initialLearnRate', 1e-4);
training = trainingOptions('adam', MaxEpochs=epochs, MiniBatchSize=miniBatch, InitialLearnRate=learnRate, Shuffle='every-epoch', ValidationData=validationAugmented, ValidationFrequency=max(1, floor(numel(trainStore.Files) / miniBatch)), Verbose=true, Plots='training-progress', ExecutionEnvironment='auto');
trainedNetwork = trainNetwork(trainAugmented, graph, training);
trained = struct('network', trainedNetwork, 'classes', string(0:4), 'architecture', "EfficientNet-B0 transfer learning", 'trainedAt', datetime('now', TimeZone='UTC'), 'trainingCount', numel(trainStore.Files), 'validationCount', numel(validationStore.Files), 'isValidated', false, 'notice', "Research model. Run locked internal and external evaluation before validation.");
if nargin >= 2 && strlength(string(modelOutputPath)) > 0, save(modelOutputPath, 'trained', '-v7.3'); end
end

function value = getOption(source, name, fallback)
if isfield(source, name), value = source.(name); else, value = fallback; end
end

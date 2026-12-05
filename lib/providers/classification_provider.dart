import 'dart:io';

import 'package:bio_pet/models/breed.dart';
import 'package:bio_pet/services/classification_service.dart';
import 'package:bio_pet/services/history_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Provider for managing classification state and operations
class ClassificationProvider extends ChangeNotifier {
  static const MethodChannel _deviceChannel = MethodChannel('bio_pet/device');

  final ClassificationService _classificationService;
  final HistoryService _historyService;
  final ImagePicker _imagePicker = ImagePicker();

  ClassificationProvider({
    required ClassificationService classificationService,
    required HistoryService historyService,
  }) : _classificationService = classificationService,
       _historyService = historyService;

  // State
  bool _isLoading = false;
  Future<void>? _initializationFuture;
  bool _isInitialized = false;
  String? _imagePath;
  List<EachBreed> _breedList = [];
  String? _errorMessage;

  // Getters
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String? get imagePath => _imagePath;
  List<EachBreed> get breedList => _breedList;
  String? get errorMessage => _errorMessage;
  bool get hasResult => _breedList.isNotEmpty;

  /// Initialize the classification service
  Future<void> initialize() {
    return _initializationFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      _setLoading(true);
      await _classificationService.initialize();
      _isInitialized = true;
      _setLoading(false);
    } catch (e) {
      _setError('Failed to initialize the classifier: $e');
      _setLoading(false);
    }
  }

  /// Pick an image from the specified source
  Future<void> pickImage(ImageSource source) async {
    try {
      // A user can tap a source before the post-frame initialization has
      // completed. Wait here so classification never races model startup.
      await initialize();
      if (!_isInitialized) return;
      _clearError();

      if (source == ImageSource.camera && !await _isCameraAvailable()) {
        _setError(
          'Camera is not available on this device. Please choose an image from Gallery.',
        );
        return;
      }

      _imagePath = null; // Clear previous image before picking
      final result = await _imagePicker.pickImage(
        source: source,
        // iOS can return HEIC originals from Photos. Asking the native picker
        // for a bounded, compressed image gives the decoder a JPEG-compatible
        // file on iPad as well as iPhone.
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 90,
      );

      if (result != null) {
        _imagePath = result.path;
        notifyListeners();
      }
    } catch (e) {
      _setError('Failed to pick image: $e');
    }
  }

  Future<bool> _isCameraAvailable() async {
    if (!Platform.isIOS) return true;

    try {
      return await _deviceChannel.invokeMethod<bool>('isCameraAvailable') ??
          false;
    } on MissingPluginException {
      // Keep the picker usable if this build is running without the native
      // availability channel (for example, during a hot reload).
      return true;
    } on PlatformException {
      return true;
    }
  }

  /// Process the selected image and classify it
  Future<void> classifyImage() async {
    await initialize();

    if (!_isInitialized) return;

    if (_imagePath == null) {
      _setError('No image selected');
      return;
    }

    try {
      _setLoading(true);
      _clearError();

      // Perform classification
      _breedList = await _classificationService.processImageFile(_imagePath!);

      if (_breedList.isEmpty) {
        throw StateError('No classification result was returned');
      }

      // Save to history
      await _historyService.saveClassification(
        imagePath: _imagePath!,
        breeds: _breedList,
      );

      _setLoading(false);
    } catch (e) {
      _setError('Classification failed: $e');
      _setLoading(false);
    }
  }

  /// Clear current classification results
  void clearResults() {
    _imagePath = null;
    _breedList = [];
    _errorMessage = null;
    notifyListeners();
  }

  // Private helpers
  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String message) {
    _errorMessage = message;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }

  @override
  void dispose() {
    _classificationService.dispose();
    super.dispose();
  }
}

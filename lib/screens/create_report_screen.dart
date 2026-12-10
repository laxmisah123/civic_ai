import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models/civic_report.dart';
import '../services/local_report_store.dart';
import '../services/location_service.dart';
import '../services/network_status_service.dart';
import '../services/report_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/report_widgets.dart';
import '../services/issue_analysis_service.dart';

class CreateReportScreen extends StatefulWidget {
  const CreateReportScreen({
    super.key,
    required this.firebaseReady,
    required this.localStore,
    required this.repository,
    required this.networkStatus,
  });

  final bool firebaseReady;
  final LocalReportStore? localStore;
  final ReportRepository? repository;
  final NetworkStatusService networkStatus;

  @override
  State<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends State<CreateReportScreen> {
  final _picker = ImagePicker();
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _departmentController = TextEditingController();
  final _locationService = LocationService();

  XFile? _image;
  Position? _position;
  IssueCategory _category = IssueCategory.pothole;
  IssueSeverity _severity = IssueSeverity.medium;
  bool _isAnalyzing = false;
  bool _isLocating = false;
  bool _isSaving = false;
  String? _analysisMessage;
  String? _locationMessage;

  bool get _cameraSupported {
    if (kIsWeb) return true;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS => true,
      _ => false,
    };
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  Future<void> _chooseImage(ImageSource source) async {
    try {
      final image = await _picker.pickImage(
        source: source,
        imageQuality: 78,
        maxWidth: 1800,
      );
      if (image == null || !mounted) return;
      setState(() {
        _image = image;
        _analysisMessage = null;
      });
    } on PlatformException catch (error) {
      if (mounted) _showMessage('Could not select the image: ${error.message}');
    } on MissingPluginException catch (error) {
      if (mounted) _showMessage('Image selection is unavailable: $error');
    }
  }

  Future<void> _showImagePicker() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.photo_camera_outlined,
                  color: AppColors.turquoise,
                ),
                title: const Text('Take a photo'),
                subtitle: _cameraSupported
                    ? null
                    : const Text('Use photo library on this device'),
                enabled: _cameraSupported,
                onTap: () async {
                  Navigator.pop(context);
                  await _chooseImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.turquoise,
                ),
                title: const Text('Choose from gallery'),
                onTap: () async {
                  Navigator.pop(context);
                  await _chooseImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _analyzeImage() async {
    final image = _image;
    if (image == null) return;
    if (!widget.firebaseReady) {
      setState(
        () => _analysisMessage =
            'Connect Firebase AI Logic to enable Gemini analysis. '
            'You can still complete this report manually.',
      );
      return;
    }

    setState(() {
      _isAnalyzing = true;
      _analysisMessage = null;
    });
    try {
      if (!await widget.networkStatus.hasNetwork) {
        setState(
          () => _analysisMessage =
              'Gemini needs an internet connection. You can fill in the '
              'report manually and save it for later.',
        );
        return;
      }

      final bytes = await image.readAsBytes();
      final analysis = await IssueAnalysisService().analyzeImage(
        imageBytes: bytes,
        mimeType: _mimeType(image),
      );
      if (!mounted) return;
      setState(() {
        _category = analysis.category;
        _severity = analysis.severity;
        _descriptionController.text = analysis.description;
        _departmentController.text = analysis.department;
        _analysisMessage = 'AI draft ready. Review it before submitting.';
      });
    } on FirebaseAIException catch (error) {
      if (mounted) {
        setState(() => _analysisMessage = 'Gemini analysis failed: $error');
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _analysisMessage = 'Firebase AI error: ${error.message}',
        );
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _analysisMessage = error.message);
    } on MissingPluginException catch (error) {
      if (mounted) {
        setState(
          () => _analysisMessage = 'AI is unavailable on this target: $error',
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _analysisMessage = 'Could not read the image: ${error.message}',
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _getLocation() async {
    setState(() {
      _isLocating = true;
      _locationMessage = null;
    });
    try {
      final position = await _locationService.getCurrentLocation();
      if (!mounted) return;
      setState(() {
        _position = position;
        _locationMessage = 'Location attached to this report.';
      });
    } on LocationFailure catch (error) {
      if (mounted) setState(() => _locationMessage = error.message);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () =>
              _locationMessage = 'Could not access location: ${error.message}',
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _saveReport() async {
    if (!_formKey.currentState!.validate()) return;
    final image = _image;
    final position = _position;
    final store = widget.localStore;
    if (image == null || position == null || store == null) {
      _showMessage(
        store == null
            ? 'Local report storage is not available on this platform.'
            : 'Add a photo and attach your location before saving.',
      );
      return;
    }

    final analysis = IssueAnalysis(
      category: _category,
      severity: _severity,
      description: _descriptionController.text.trim(),
      department: _departmentController.text.trim(),
    );

    setState(() => _isSaving = true);
    String message = 'Report saved on this device. It will sync when online.';
    try {
      await store.saveDraft(
        image: image,
        analysis: analysis,
        latitude: position.latitude,
        longitude: position.longitude,
      );

      final repository = widget.repository;
      if (widget.firebaseReady &&
          repository != null &&
          await widget.networkStatus.hasNetwork) {
        try {
          await repository.syncPendingReports();
          message = 'Report submitted successfully.';
        } on FirebaseException catch (error) {
          message =
              'Saved on this device. Upload is pending: '
              '${error.message ?? error.code}';
        } on MissingPluginException catch (error) {
          message = 'Saved locally. Cloud sync is unavailable: $error';
        } on PlatformException catch (error) {
          message =
              'Saved locally. Cloud sync failed: ${error.message ?? error.code}';
        }
      }
    } on HiveError catch (error) {
      if (mounted) _showMessage('Could not save this report locally: $error');
      return;
    } on PlatformException catch (error) {
      if (mounted) _showMessage('Could not save this report: ${error.message}');
      return;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }

    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  String _mimeType(XFile image) {
    final mimeType = image.mimeType;
    if (mimeType != null && mimeType.startsWith('image/')) return mimeType;
    return switch (image.name.split('.').last.toLowerCase()) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create a civic report')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
          children: [
            ContentWidth(
              maxWidth: 680,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'What needs attention?',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Add a photo, review the AI suggestion, then share a '
                    'location with your report.',
                    style: TextStyle(color: AppColors.muted, height: 1.45),
                  ),
                  const SizedBox(height: 20),
                  _PhotoPicker(image: _image, onTap: _showImagePicker),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _image == null || _isAnalyzing
                        ? null
                        : _analyzeImage,
                    icon: _isAnalyzing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome_outlined),
                    label: Text(
                      _isAnalyzing ? 'Analyzing image…' : 'Analyze with Gemini',
                    ),
                  ),
                  if (_analysisMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _analysisMessage!,
                      style: const TextStyle(
                        color: AppColors.muted,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Text(
                    'Report details',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<IssueCategory>(
                    initialValue: _category,
                    decoration: const InputDecoration(
                      labelText: 'Issue category',
                    ),
                    items: IssueCategory.values
                        .map(
                          (category) => DropdownMenuItem(
                            value: category,
                            child: Text(category.label),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _category = value);
                      if (_departmentController.text.isEmpty) {
                        _departmentController.text = value.defaultDepartment;
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<IssueSeverity>(
                    initialValue: _severity,
                    decoration: const InputDecoration(labelText: 'Severity'),
                    items: IssueSeverity.values
                        .map(
                          (severity) => DropdownMenuItem(
                            value: severity,
                            child: Text(severity.label),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _severity = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descriptionController,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: 600,
                    decoration: const InputDecoration(
                      labelText: 'Describe the issue',
                      hintText: 'What did you notice?',
                      alignLabelWithHint: true,
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Add a short description.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _departmentController,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Recommended department',
                      hintText: 'For example, Municipal Ward Office',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Add a department for review.'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  SurfacePanel(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: AppColors.turquoise,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Report location',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _position == null
                                    ? _locationMessage ??
                                          'Attach your current GPS position'
                                    : '${_position!.latitude.toStringAsFixed(5)}, '
                                          '${_position!.longitude.toStringAsFixed(5)}',
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: _isLocating ? null : _getLocation,
                          child: _isLocating
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(_position == null ? 'Attach' : 'Refresh'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Your photo and report stay on this device if you are '
                    'offline. Gemini analysis and cloud submission require '
                    'internet access.',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isSaving || _isAnalyzing ? null : _saveReport,
                      icon: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.navy,
                              ),
                            )
                          : const Icon(Icons.send_outlined),
                      label: Text(_isSaving ? 'Saving…' : 'Save civic report'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({required this.image, required this.onTap});

  final XFile? image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: image == null ? 'Add an issue photo' : 'Change issue photo',
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            height: 220,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: image == null
                ? const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_outlined,
                        size: 38,
                        color: AppColors.turquoise,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'Add a clear photo of the issue',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Camera or photo library',
                        style: TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                    ],
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(19),
                    child: FutureBuilder(
                      future: image!.readAsBytes(),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return Center(
                            child: Text(
                              'Could not preview ${image!.name}',
                              textAlign: TextAlign.center,
                            ),
                          );
                        }
                        if (!snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        return Image.memory(
                          snapshot.data!,
                          fit: BoxFit.cover,
                          width: double.infinity,
                        );
                      },
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

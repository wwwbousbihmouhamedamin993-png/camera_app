import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pose_detection/flutter_pose_detection.dart';
import 'package:permission_handler/permission_handler.dart';

// ============================================================================
// CAMERA VIEW SCREEN WITH POSE DETECTION
// A camera app that demonstrates:
// - Permission handling
// - Camera initialization
// - Live pose detection (face detection not applicable - pose only)
// - Photo capture
// - Video recording
// ============================================================================

class CameraView extends StatefulWidget {
  const CameraView({super.key});

  @override
  State<CameraView> createState() => _CameraViewState();
}

class _CameraViewState extends State<CameraView> {
  // ==========================================================================
  // STATE VARIABLES
  // ==========================================================================

  CameraController? _controller; // Controls camera operations
  List<CameraDescription>? _cameras; // Available cameras on device
  bool _isInitialized = false; // Camera ready flag
  bool _permissionDenied = false; // Permission denied flag
  String? _errorMessage; // Error message to display
  XFile? _capturedImage; // Recently captured photo
  int _currentCameraIndex = 0; // Current camera index
  bool _isRecording = false; // Is video currently recording?
  XFile? _recordedVideo; // Recently recorded video file

  // Pose detection variables
  NpuPoseDetector? _detector; // Pose detector instance
  List<Pose> _poses = []; // Detected poses
  StreamSubscription<FrameResult>? _cameraDetectionSubscription;

  // ==========================================================================
  // LIFECYCLE METHODS
  // ==========================================================================

  @override
  void initState() {
    super.initState();
    _initCamera(); // Start camera when screen loads
  }

  @override
  void dispose() {
    _controller?.dispose(); // Clean up camera resources
    _cameraDetectionSubscription?.cancel(); // Stop pose detection stream
    _detector?.dispose(); // Close pose detector
    super.dispose();
  }

  // ==========================================================================
  // CAMERA SETUP
  // ==========================================================================

  /// Initialize camera with permission request
  Future<void> _initCamera() async {
    try {
      // Check initial status BEFORE requesting
      final cameraStatusBefore = await Permission.camera.status;
      final micStatusBefore = await Permission.microphone.status;

      // Request camera and microphone permissions (required for camera functionality)
      final cameraStatus = await Permission.camera.request();

      final microphoneStatus = await Permission.microphone.request();

      // Request storage permission (optional for ML model downloads)
      final storageStatus = await Permission.storage.request();

      if (cameraStatus.isGranted && microphoneStatus.isGranted) {
        await _setupCamera();
      } else {
        _handlePermissionDenied();
      }
    } catch (e, stackTrace) {
      debugPrint('ERROR in _initCamera: $e');
      debugPrint('Stack trace: $stackTrace');
      _handlePermissionDenied();
    }
  }

  /// Set up camera controller after permission is granted
  Future<void> _setupCamera() async {
    try {
      // Get all available cameras
      _cameras = await availableCameras();

      if (_cameras == null || _cameras!.isEmpty) {
        _showError('No cameras found on this device');
        return;
      }

      // Create and initialize camera controller
      await _initializeController();
    } catch (e) {
      _showError('Error initializing camera: $e');
    }
  }

  /// Create and initialize the camera controller
  Future<void> _initializeController() async {
    _controller = CameraController(
      _cameras![_currentCameraIndex],
      ResolutionPreset.high,
      enableAudio: true,
    );

    await _controller!.initialize();

    if (mounted) {
      setState(() {
        _isInitialized = true;
        _errorMessage = null;
      });

      // Initialize pose detector after camera is ready
      await _initializeDetector();

      // Start camera detection stream
      await _startCameraDetection();
    }
  }

  /// Initialize the pose detector
  Future<void> _initializeDetector() async {
    try {
      // Try different configurations
      _detector = NpuPoseDetector(config: PoseDetectorConfig.realtime());

      // Initialize the detector (loads ML models)
      final mode = await _detector!.initialize();

      if (mounted) {
        setState(() {
          // Detector ready
        });
      }
    } catch (e) {
      debugPrint('Pose detector initialization failed: $e');
      debugPrint('Error details: ${e.toString()}');

      // Try fallback configuration
      await _tryFallbackDetector();
    }
  }

  /// Try fallback detector configuration
  Future<void> _tryFallbackDetector() async {
    try {
      // Try simpler configuration
      _detector = NpuPoseDetector(
        config: PoseDetectorConfig(
          mode: DetectionMode.fast,
          maxPoses: 1,
          minConfidence: 0.3,
        ),
      );

      final mode = await _detector!.initialize();

      if (mounted) {
        setState(() {
          // Detector ready
        });
      }
    } catch (e) {
      debugPrint('Fallback detector also failed: $e');
      _showError(
        'Pose detection unavailable: Failed to load ML model. Check internet connection and storage permissions.',
      );
    }
  }

  /// Start camera detection stream
  Future<void> _startCameraDetection() async {
    if (_detector == null) return;

    try {
      // Cancel any existing subscription
      await _cameraDetectionSubscription?.cancel();

      // Start the built-in camera detection
      _cameraDetectionSubscription = _detector!.startCameraDetection().listen(
        (frameResult) {
          if (mounted && frameResult.result.hasPoses) {
            setState(() {
              _poses = frameResult.result.poses;
            });
          } else if (mounted) {
            setState(() {
              _poses = [];
            });
          }
        },
        onError: (error) {
          debugPrint('Camera detection error: $error');
        },
      );
    } catch (e) {
      debugPrint('Error starting camera detection: $e');
    }
  }

  /// Switch camera method
  Future<void> _switchCamera() async {
    if (_cameras == null || _cameras!.length <= 1) {
      _showError('Only one camera available');
      return;
    }

    // Toggle camera index
    _currentCameraIndex = _currentCameraIndex == 0 ? 1 : 0;

    // Stop current detection
    await _cameraDetectionSubscription?.cancel();
    await _controller?.dispose();

    // Reinitialize with new camera
    await _initializeController();
  }

  /// Handle case when user denies camera permission
  void _handlePermissionDenied() {
    setState(() {
      _permissionDenied = true;
      _errorMessage = 'Camera permission denied';
    });
  }

  // ==========================================================================
  // PHOTO CAPTURE
  // ==========================================================================

  /// Take a photo using the camera
  Future<void> _takePicture() async {
    if (_controller == null || !_controller!.value.isInitialized) {
      return;
    }

    try {
      final image = await _controller!.takePicture();

      if (mounted) {
        setState(() {
          _capturedImage = image;
        });
      }
    } catch (e) {
      _showError('Error taking picture: $e');
    }
  }

  /// Clear captured image to allow retake
  void _retakePicture() {
    setState(() {
      _capturedImage = null;
    });
  }

  /// Handle when user accepts the captured photo
  void _acceptPhoto() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Photo captured!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  // ==========================================================================
  // VIDEO RECORDING
  // ==========================================================================

  /// Start recording a video
  Future<void> _startVideoRecording() async {
    if (_controller == null || !_controller!.value.isInitialized) {
      return;
    }

    try {
      await _controller!.startVideoRecording();

      if (mounted) {
        setState(() {
          _isRecording = true;
        });
      }
    } catch (e) {
      _showError('Error starting video recording: $e');
    }
  }

  /// Stop recording and save the video file
  Future<void> _stopVideoRecording() async {
    if (_controller == null || !_controller!.value.isInitialized) {
      return;
    }

    try {
      final video = await _controller!.stopVideoRecording();

      if (mounted) {
        setState(() {
          _isRecording = false;
          _recordedVideo = video;
        });
      }
    } catch (e) {
      _showError('Error stopping video recording: $e');
      setState(() {
        _isRecording = false;
      });
    }
  }

  /// Toggle between recording and stopping
  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopVideoRecording();
    } else {
      await _startVideoRecording();
    }
  }

  /// Clear recorded video to allow new recording
  void _retakeVideo() {
    setState(() {
      _recordedVideo = null;
    });
  }

  /// Handle when user accepts the recorded video
  void _acceptVideo() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Video recorded!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  // ==========================================================================
  // ERROR HANDLING
  // ==========================================================================

  /// Show error message with retry button
  void _showError(String message) {
    setState(() {
      _errorMessage = message;
    });
  }

  // ==========================================================================
  // UI BUILD METHODS
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    if (_hasError) return _buildErrorScreen();
    if (_permissionDenied) return _buildPermissionDeniedScreen();
    if (!_isInitialized) return _buildLoadingScreen();
    if (_capturedImage != null) return _buildReviewScreen();
    if (_recordedVideo != null) return _buildVideoReviewScreen();

    return _buildCameraPreviewScreen();
  }

  // ---------- Error Screen ----------
  Widget _buildErrorScreen() {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _initCamera, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  // ---------- Permission Denied Screen ----------
  Widget _buildPermissionDeniedScreen() {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.camera_alt, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'Camera permission is required',
              style: TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () async {
                await openAppSettings();
              },
              child: const Text('Open Settings'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Loading Screen ----------
  Widget _buildLoadingScreen() {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Initializing camera and pose detector...'),
          ],
        ),
      ),
    );
  }

  // ---------- Photo Review Screen ----------
  Widget _buildReviewScreen() {
    return Scaffold(
      appBar: AppBar(title: const Text('Review Photo')),
      body: Column(
        children: [
          Expanded(
            child: Image.file(File(_capturedImage!.path), fit: BoxFit.contain),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [_buildRetakeButton(), _buildAcceptButton()],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Video Review Screen ----------
  Widget _buildVideoReviewScreen() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Review Video'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: _retakeVideo,
            tooltip: 'Delete Video',
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.videocam, size: 100, color: Colors.grey),
                  const SizedBox(height: 16),
                  Text(
                    'Video saved: ${_recordedVideo!.path}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Video player not implemented\n(requires video_player package)',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [_buildRetakeVideoButton(), _buildAcceptVideoButton()],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Camera Preview Screen with Pose Overlay ----------
  Widget _buildCameraPreviewScreen() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Camera with Pose Detection'),
        actions: [
          IconButton(
            icon: const Icon(Icons.cameraswitch),
            onPressed: _switchCamera,
            tooltip: 'Switch Camera',
          ),
        ],
      ),
      body: Column(
        children: [
          // Camera preview with pose overlay and recording indicator
          Expanded(
            child: Stack(
              children: [
                Center(child: CameraPreview(_controller!)),
                // Pose detection overlay
                CustomPaint(
                  painter: PosePainter(poses: _poses),
                  size: Size.infinite,
                ),
                // Recording indicator
                if (_isRecording)
                  Positioned(
                    top: 20,
                    left: 20,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(
                            Icons.fiber_manual_record,
                            color: Colors.red,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'REC',
                            style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Button row with photo and video controls
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Video recording button
                FloatingActionButton(
                  onPressed: _toggleRecording,
                  backgroundColor: _isRecording ? Colors.red : Colors.blue,
                  child: Icon(
                    _isRecording ? Icons.stop : Icons.videocam,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 32),
                // Photo capture button
                FloatingActionButton(
                  onPressed: _takePicture,
                  backgroundColor: Colors.white,
                  child: const Icon(
                    Icons.camera_alt,
                    color: Colors.black,
                    size: 32,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // WIDGET FACTORY METHODS
  // ==========================================================================

  Widget _buildRetakeButton() {
    return ElevatedButton.icon(
      onPressed: _retakePicture,
      icon: const Icon(Icons.refresh),
      label: const Text('Retake'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      ),
    );
  }

  Widget _buildAcceptButton() {
    return ElevatedButton.icon(
      onPressed: _acceptPhoto,
      icon: const Icon(Icons.check),
      label: const Text('Use Photo'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      ),
    );
  }

  Widget _buildRetakeVideoButton() {
    return ElevatedButton.icon(
      onPressed: _retakeVideo,
      icon: const Icon(Icons.refresh),
      label: const Text('Retake'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      ),
    );
  }

  Widget _buildAcceptVideoButton() {
    return ElevatedButton.icon(
      onPressed: _acceptVideo,
      icon: const Icon(Icons.check),
      label: const Text('Use Video'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      ),
    );
  }

  // ==========================================================================
  // GETTERS
  // ==========================================================================

  bool get _hasError => _errorMessage != null;
}

// ============================================================================
// POSE PAINTER
// Custom painter to draw pose landmarks on the camera preview
// ============================================================================

class PosePainter extends CustomPainter {
  final List<Pose> poses;

  PosePainter({required this.poses});

  @override
  void paint(Canvas canvas, Size size) {
    if (poses.isEmpty) return;

    final paint = Paint()
      ..color = Colors.green
      ..strokeWidth = 4.0
      ..style = PaintingStyle.fill;

    final linePaint = Paint()
      ..color = Colors.yellow
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;

    for (final pose in poses) {
      // Draw all landmarks as circles
      for (final landmark in pose.landmarks) {
        final point = Offset(landmark.x.toDouble(), landmark.y.toDouble());
        canvas.drawCircle(point, 5.0, paint);
      }

      // Draw connections between landmarks
      _drawConnections(canvas, pose, linePaint);
    }
  }

  /// Draw skeleton connections between pose landmarks
  void _drawConnections(Canvas canvas, Pose pose, Paint paint) {
    // Define pose connections (based on MediaPipe pose topology)
    final connections = [
      // Torso
      (LandmarkType.leftShoulder, LandmarkType.rightShoulder),
      (LandmarkType.leftShoulder, LandmarkType.leftHip),
      (LandmarkType.rightShoulder, LandmarkType.rightHip),
      (LandmarkType.leftHip, LandmarkType.rightHip),
      // Left arm
      (LandmarkType.leftShoulder, LandmarkType.leftElbow),
      (LandmarkType.leftElbow, LandmarkType.leftWrist),
      // Right arm
      (LandmarkType.rightShoulder, LandmarkType.rightElbow),
      (LandmarkType.rightElbow, LandmarkType.rightWrist),
      // Left leg
      (LandmarkType.leftHip, LandmarkType.leftKnee),
      (LandmarkType.leftKnee, LandmarkType.leftAnkle),
      // Right leg
      (LandmarkType.rightHip, LandmarkType.rightKnee),
      (LandmarkType.rightKnee, LandmarkType.rightAnkle),
      // Face
      (LandmarkType.leftShoulder, LandmarkType.leftEar),
      (LandmarkType.rightShoulder, LandmarkType.rightEar),
      (LandmarkType.leftShoulder, LandmarkType.nose),
      (LandmarkType.rightShoulder, LandmarkType.nose),
    ];

    for (final (startType, endType) in connections) {
      final start = pose.getLandmark(startType);
      final end = pose.getLandmark(endType);

      if (start != null && end != null) {
        final startPoint = Offset(start.x.toDouble(), start.y.toDouble());
        final endPoint = Offset(end.x.toDouble(), end.y.toDouble());
        canvas.drawLine(startPoint, endPoint, paint);
      }
    }
  }

  @override
  bool shouldRepaint(PosePainter oldDelegate) {
    return oldDelegate.poses != poses;
  }
}

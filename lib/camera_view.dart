import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

// ============================================================================
// CAMERA VIEW SCREEN
// A simple camera app that demonstrates:
// - Permission handling
// - Camera initialization
// - Live preview
// - Photo capture
// - Image review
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
    super.dispose();
  }

  // ==========================================================================
  // CAMERA SETUP
  // ==========================================================================

  /// Initialize camera with permission request
  Future<void> _initCamera() async {
    // Request camera and microphone permissions from user
    // Microphone is needed for video recording with audio
    final cameraStatus = await Permission.camera.request();
    final microphoneStatus = await Permission.microphone.request();

    if (cameraStatus.isGranted && microphoneStatus.isGranted) {
      await _setupCamera();
    } else {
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
      _cameras![_currentCameraIndex], // Use back camera (first in list)
      ResolutionPreset.high, // High quality for both photos and video
      enableAudio: true, // Enable audio for video recording
    );

    await _controller!.initialize();

    if (mounted) {
      // Check if widget is still mounted before
      //updating state to prevent setState() on disposed widget
      setState(() {
        _isInitialized = true;
        _errorMessage = null;
      });
    }
  }

  /// Switch camera method
  Future<void> _switchCamera() async {
    // Check if we have multiple cameras to switch between
    if (_cameras == null || _cameras!.length <= 1) {
      _showError('Only one camera available');
      return;
    }

    // Toggle between 0 and 1 (front/back camera)
    if (_currentCameraIndex == 0) {
      _currentCameraIndex = 1;
    } else {
      _currentCameraIndex = 0;
    }

    await _controller?.dispose();
    await _initializeController(); // Make sure this uses _currentCameraIndex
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
      return; // Camera not ready
    }

    try {
      final image = await _controller!.takePicture();

      if (mounted) {
        // Check if widget is still mounted before
        // updating state to prevent setState() on disposed widget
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
    // TODO: Add your logic to save/share the photo here
  }

  // ==========================================================================
  // VIDEO RECORDING
  // ==========================================================================

  /// Start recording a video
  /// This method initializes video recording with the camera controller
  Future<void> _startVideoRecording() async {
    // Safety check: make sure camera is ready
    if (_controller == null || !_controller!.value.isInitialized) {
      return;
    }

    try {
      // Start recording
      // The camera will record video and audio (if enabled)
      await _controller!.startVideoRecording();

      // Update UI to show recording state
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
      // Stop the recording and get the video file
      final video = await _controller!.stopVideoRecording();

      if (mounted) {
        setState(() {
          _isRecording = false; // Recording stopped
          _recordedVideo = video; // Save the video file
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
  /// This is a convenience method for the UI button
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
    // TODO: Add your logic to save/share the video here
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
    // Build appropriate screen based on current state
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
            Text('Initializing camera...'),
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
          // Add a delete button to remove the video
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: _retakeVideo,
            tooltip: 'Delete Video',
          ),
        ],
      ),
      body: Column(
        children: [
          // Video player would go here
          // For simplicity, we'll just show a placeholder
          // In a real app, you'd use the video_player package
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

  // ---------- Camera Preview Screen ----------
  Widget _buildCameraPreviewScreen() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Camera'),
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
          // Camera preview with recording indicator
          Expanded(
            child: Stack(
              children: [
                Center(child: CameraPreview(_controller!)),
                // Recording indicator (red dot + timer)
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

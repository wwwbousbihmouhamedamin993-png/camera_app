import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_pose_detection/flutter_pose_detection.dart';
import 'package:image/image.dart' as image_lib;
import 'package:permission_handler/permission_handler.dart';

class CameraDetectionPage extends StatefulWidget {
  final NpuPoseDetector detector;

  const CameraDetectionPage({super.key, required this.detector});

  @override
  State<CameraDetectionPage> createState() => _CameraDetectionPageState();
}

class _CameraDetectionPageState extends State<CameraDetectionPage> {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isInitialized = false;
  bool _permissionDenied = false;
  String? _errorMessage;
  XFile? _capturedImage;
  int _currentCameraIndex = 0;
  bool _isRecording = false;
  XFile? _recordedVideo;

  // Pose detection variables
  List<Pose> _poses = [];
  NpuPoseDetector? _detector;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _initializeDetector();
    _initCamera();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    try {
      final cameraStatusBefore = await Permission.camera.status;
      final micStatusBefore = await Permission.microphone.status;

      final cameraStatus = await Permission.camera.request();
      final microphoneStatus = await Permission.microphone.request();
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

  Future<void> _setupCamera() async {
    try {
      _cameras = await availableCameras();

      if (_cameras == null || _cameras!.isEmpty) {
        _showError('No cameras found on this device');
        return;
      }

      await _initializeController();
    } catch (e) {
      debugPrint('Error in _setupCamera: $e');
      _showError('Error initializing camera: $e');
    }
  }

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

      await _startCameraDetection();
    }
  }

  Future<void> _startCameraDetection() async {
    if (_detector == null) return;

    try {
      await _controller!.startImageStream((CameraImage image) async {
        if (_isProcessing) {
          return;
        }
        _isProcessing = true;

        try {
          final bytes = _yuvToJpeg(image);
          if (bytes == null) {
            _isProcessing = false;
            return;
          }

          final result = await _detector!.detectPose(bytes);

          if (mounted) {
            setState(() {
              _poses = result.hasPoses ? result.poses : [];
            });
          }
        } catch (e) {
          debugPrint('Detection error: $e');
          debugPrint('Error stack: ${StackTrace.current}');
        } finally {
          _isProcessing = false;
        }
      });
    } catch (e) {
      debugPrint('Error starting camera detection: $e');
      debugPrint('Error stack: ${StackTrace.current}');
    }
  }

  /// Initialize the pose detector from the widget parameter
  Future<void> _initializeDetector() async {
    try {
      _detector = widget.detector;

      // Add a small delay to ensure detector is fully ready
      await Future.delayed(const Duration(milliseconds: 500));
    } catch (e) {
      debugPrint('Error assigning detector: $e');
    }
  }

  Uint8List? _yuvToJpeg(CameraImage image) {
    try {
      // YUV420 → use only Y plane as grayscale JPEG
      // proper conversion needs image package
      final img = image_lib.Image.fromBytes(
        width: image.width,
        height: image.height,
        bytes: image.planes[0].bytes.buffer,
        format: image_lib.Format.uint8,
        numChannels: 1,
      );

      final jpegBytes = image_lib.encodeJpg(img);
      return jpegBytes;
    } catch (e) {
      debugPrint('JPEG conversion error: $e');
      return null;
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras == null || _cameras!.length <= 1) {
      _showError('Only one camera available');
      return;
    }

    _currentCameraIndex = _currentCameraIndex == 0 ? 1 : 0;

    await _controller?.stopImageStream();
    await _controller?.dispose();

    await _initializeController();
  }

  void _handlePermissionDenied() {
    setState(() {
      _permissionDenied = true;
      _errorMessage = 'Camera permission denied';
    });
  }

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

  void _retakePicture() {
    setState(() {
      _capturedImage = null;
    });
  }

  void _acceptPhoto() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Photo captured!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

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

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopVideoRecording();
    } else {
      await _startVideoRecording();
    }
  }

  void _retakeVideo() {
    setState(() {
      _recordedVideo = null;
    });
  }

  void _acceptVideo() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Video recorded!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _showError(String message) {
    setState(() {
      _errorMessage = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) return _buildErrorScreen();
    if (_permissionDenied) return _buildPermissionDeniedScreen();
    if (!_isInitialized) return _buildLoadingScreen();
    if (_capturedImage != null) return _buildReviewScreen();
    if (_recordedVideo != null) return _buildVideoReviewScreen();

    return _buildCameraPreviewScreen();
  }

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
          Expanded(
            child: Stack(
              children: [
                Center(child: CameraPreview(_controller!)),
                CustomPaint(
                  painter: PosePainter(poses: _poses),
                  size: Size.infinite,
                ),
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
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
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

  bool get _hasError => _errorMessage != null;
}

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
      for (final landmark in pose.landmarks) {
        // multiply by canvas size to get real pixel position
        final point = Offset(landmark.x * size.width, landmark.y * size.height);
        canvas.drawCircle(point, 5.0, paint);
      }

      _drawConnections(canvas, pose, linePaint, size);
    }
  }

  void _drawConnections(Canvas canvas, Pose pose, Paint paint, Size size) {
    final connections = [
      (LandmarkType.leftShoulder, LandmarkType.rightShoulder),
      (LandmarkType.leftShoulder, LandmarkType.leftHip),
      (LandmarkType.rightShoulder, LandmarkType.rightHip),
      (LandmarkType.leftHip, LandmarkType.rightHip),
      (LandmarkType.leftShoulder, LandmarkType.leftElbow),
      (LandmarkType.leftElbow, LandmarkType.leftWrist),
      (LandmarkType.rightShoulder, LandmarkType.rightElbow),
      (LandmarkType.rightElbow, LandmarkType.rightWrist),
      (LandmarkType.leftHip, LandmarkType.leftKnee),
      (LandmarkType.leftKnee, LandmarkType.leftAnkle),
      (LandmarkType.rightHip, LandmarkType.rightKnee),
      (LandmarkType.rightKnee, LandmarkType.rightAnkle),
      (LandmarkType.leftShoulder, LandmarkType.leftEar),
      (LandmarkType.rightShoulder, LandmarkType.rightEar),
      (LandmarkType.leftShoulder, LandmarkType.nose),
      (LandmarkType.rightShoulder, LandmarkType.nose),
    ];

    for (final (startType, endType) in connections) {
      final start = pose.getLandmark(startType);
      final end = pose.getLandmark(endType);

      if (start != null && end != null) {
        final startPoint = Offset(start.x * size.width, start.y * size.height);
        final endPoint = Offset(end.x * size.width, end.y * size.height);
        canvas.drawLine(startPoint, endPoint, paint);
      }
    }
  }

  @override
  bool shouldRepaint(PosePainter oldDelegate) {
    return oldDelegate.poses != poses;
  }
}

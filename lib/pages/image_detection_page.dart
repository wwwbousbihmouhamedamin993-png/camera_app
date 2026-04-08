import 'package:flutter/material.dart';
import 'package:flutter_pose_detection/flutter_pose_detection.dart';

class ImageDetectionPage extends StatefulWidget {
  final NpuPoseDetector detector;

  const ImageDetectionPage({super.key, required this.detector});

  @override
  State<ImageDetectionPage> createState() => _ImageDetectionPageState();
}

class _ImageDetectionPageState extends State<ImageDetectionPage> {
  List<Pose>? _poses;
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Image Detection')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.image, size: 100, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'Image Detection',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Select an image to detect poses',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _isProcessing ? null : _pickAndDetect,
              icon: _isProcessing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.photo_library),
              label: Text(_isProcessing ? 'Processing...' : 'Pick Image'),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
            ],
            if (_poses != null) ...[
              const SizedBox(height: 24),
              Text(
                'Detected ${_poses!.length} pose(s)',
                style: const TextStyle(fontSize: 16, color: Colors.green),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndDetect() async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
      _poses = null;
    });

    try {
      // TODO: Implement image picker and pose detection
      // This would use widget.detector.detectImage(image) or similar
      await Future.delayed(const Duration(seconds: 1));

      if (mounted) {
        setState(() {
          _poses = []; // Placeholder - would contain actual poses
          _isProcessing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Error: $e';
          _isProcessing = false;
        });
      }
    }
  }
}

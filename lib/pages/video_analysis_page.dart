import 'package:flutter/material.dart';
import 'package:flutter_pose_detection/flutter_pose_detection.dart';

class VideoAnalysisPage extends StatefulWidget {
  final NpuPoseDetector detector;

  const VideoAnalysisPage({super.key, required this.detector});

  @override
  State<VideoAnalysisPage> createState() => _VideoAnalysisPageState();
}

class _VideoAnalysisPageState extends State<VideoAnalysisPage> {
  List<List<Pose>>? _poseSequences;
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Video Analysis')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.movie, size: 100, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'Video Analysis',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Select a video to analyze poses',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _isProcessing ? null : _pickAndAnalyze,
              icon: _isProcessing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.video_library),
              label: Text(_isProcessing ? 'Processing...' : 'Pick Video'),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
            ],
            if (_poseSequences != null) ...[
              const SizedBox(height: 24),
              Text(
                'Analyzed ${_poseSequences!.length} frames',
                style: const TextStyle(fontSize: 16, color: Colors.green),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndAnalyze() async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
      _poseSequences = null;
    });

    try {
      // TODO: Implement video picker and pose analysis
      // This would use widget.detector.analyzeVideo(videoFile) or similar
      await Future.delayed(const Duration(seconds: 2));

      if (mounted) {
        setState(() {
          _poseSequences =
              []; // Placeholder - would contain pose sequences per frame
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

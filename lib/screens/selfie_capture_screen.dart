import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../utils/portrait_photo.dart';

class SelfieCaptureScreen extends StatefulWidget {
  const SelfieCaptureScreen({super.key});

  @override
  State<SelfieCaptureScreen> createState() => _SelfieCaptureScreenState();
}

class _SelfieCaptureScreenState extends State<SelfieCaptureScreen> {
  CameraController? _controller;
  String? _error;
  bool _initializing = true;
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    CameraController? controller;
    try {
      final permission = await Permission.camera.request();
      if (!permission.isGranted) {
        throw StateError(
          permission.isPermanentlyDenied
              ? 'Izin kamera diblokir. Aktifkan izin kamera melalui pengaturan aplikasi.'
              : 'Izinkan akses kamera untuk mengambil selfie absensi.',
        );
      }

      final cameras = await availableCameras();
      CameraDescription? frontCamera;
      for (final camera in cameras) {
        if (camera.lensDirection == CameraLensDirection.front) {
          frontCamera = camera;
          break;
        }
      }
      if (frontCamera == null) {
        throw StateError('Kamera depan tidak tersedia pada perangkat ini.');
      }

      controller = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.iOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);

      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _initializing = false;
        _error = null;
      });
    } on CameraException catch (error) {
      await controller?.dispose();
      _setInitializationError(
        error.description ?? 'Kamera gagal dibuka (${error.code}).',
      );
    } on PlatformException catch (error) {
      await controller?.dispose();
      _setInitializationError(
        error.message ?? 'Kamera gagal dibuka pada perangkat ini.',
      );
    } on StateError catch (error) {
      await controller?.dispose();
      _setInitializationError(error.message);
    }
  }

  void _setInitializationError(String? message) {
    if (!mounted) return;
    setState(() {
      _error = message ?? 'Kamera tidak dapat dibuka.';
      _initializing = false;
    });
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _capturing) {
      return;
    }

    setState(() {
      _capturing = true;
      _error = null;
    });

    try {
      final photo = await controller.takePicture();
      final jpeg = resizeJpegForUpload(await photo.readAsBytes());

      if (!mounted) return;
      Navigator.of(context).pop('data:image/jpeg;base64,${base64Encode(jpeg)}');
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.description ?? 'Gagal mengambil foto dari kamera.';
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message ?? 'Gagal mengambil foto selfie.');
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      appBar: AppBar(title: const Text('Foto selfie absensi')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text(
                'Pastikan wajah terlihat jelas di kamera. Foto tidak akan '
                'dipotong ke bingkai tertentu.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Center(
                  child: _initializing
                      ? const CircularProgressIndicator()
                      : controller == null
                      ? Text(
                          _error ?? 'Kamera tidak dapat dibuka.',
                          textAlign: TextAlign.center,
                        )
                      : Center(child: CameraPreview(controller)),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: controller == null || _capturing ? null : _capture,
                icon: _capturing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.camera_alt),
                label: const Text('Ambil selfie'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

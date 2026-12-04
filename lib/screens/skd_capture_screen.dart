import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../utils/portrait_photo.dart';

class SkdCaptureScreen extends StatefulWidget {
  const SkdCaptureScreen({super.key});

  @override
  State<SkdCaptureScreen> createState() => _SkdCaptureScreenState();
}

class _SkdCaptureScreenState extends State<SkdCaptureScreen> {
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
              : 'Izinkan akses kamera untuk memotret dokumen SKD.',
        );
      }

      final cameras = await availableCameras();
      CameraDescription? backCamera;
      for (final camera in cameras) {
        if (camera.lensDirection == CameraLensDirection.back) {
          backCamera = camera;
          break;
        }
      }
      if (backCamera == null) {
        throw StateError('Kamera belakang tidak tersedia pada perangkat ini.');
      }

      controller = CameraController(
        backCamera,
        ResolutionPreset.high,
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
      final jpeg = compressJpegForUpload(await photo.readAsBytes());

      if (!mounted) return;
      Navigator.of(context).pop<Uint8List>(jpeg);
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.description ?? 'Gagal mengambil foto dokumen SKD.';
      });
    } on FileSystemException catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Foto gagal dibaca: ${error.message}');
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message ?? 'Gagal mengambil foto SKD.');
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
      appBar: AppBar(title: const Text('Foto dokumen SKD')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text(
                'Letakkan dokumen di tempat terang dan pastikan seluruh tulisan '
                'terlihat jelas.',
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
                      : CameraPreview(controller),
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
                label: Text(_capturing ? 'Memproses foto...' : 'Ambil foto'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

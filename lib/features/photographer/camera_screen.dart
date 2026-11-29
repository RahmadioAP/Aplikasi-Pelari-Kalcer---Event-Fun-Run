import 'dart:io';
import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';

/// Layar kamera fullscreen untuk fotografer.
/// Mengembalikan [List<File>] foto via [Navigator.pop].
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  // ── State ──────────────────────────────────────────────────────────────
  List<CameraDescription> _cameras = [];
  CameraController? _ctrl;
  Future<void> _controllerDisposal = Future<void>.value();
  int _camIndex = 0;

  _CamState _state = _CamState.requestingPermission;
  String _errorMsg = '';
  bool _takingPhoto = false;
  FlashMode _flash = FlashMode.auto;
  int _initializationAttempt = 0;
  bool _isBootstrapping = false;
  bool _isInitializingCamera = false;

  final List<File> _captured = [];

  // ── Lifecycle ──────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _ctrl;
    if (state == AppLifecycleState.inactive) {
      if (ctrl == null) return;
      _ctrl = null;
      _controllerDisposal = ctrl.dispose();
      if (mounted) setState(() => _state = _CamState.requestingPermission);
    } else if (state == AppLifecycleState.resumed) {
      _bootstrap();
    }
  }

  // ── Permission → Camera init ───────────────────────────────────────────
  Future<void> _bootstrap() async {
    if (!mounted || _isBootstrapping) return;
    _isBootstrapping = true;
    setState(() => _state = _CamState.requestingPermission);

    // 1. Minta izin kamera
    final status = await Permission.camera.request();

    if (!mounted) {
      _isBootstrapping = false;
      return;
    }

    if (status.isPermanentlyDenied) {
      _isBootstrapping = false;
      setState(() {
        _state = _CamState.permissionDeniedPermanently;
        _errorMsg =
            'Izin kamera ditolak secara permanen. Aktifkan di Pengaturan aplikasi.';
      });
      return;
    }

    if (!status.isGranted) {
      _isBootstrapping = false;
      setState(() {
        _state = _CamState.permissionDenied;
        _errorMsg = 'Izin kamera diperlukan untuk menggunakan fitur ini.';
      });
      return;
    }

    // 2. Dapatkan daftar kamera
    await _initCamera();
    _isBootstrapping = false;
  }

  Future<void> _initCamera() async {
    if (!mounted || _isInitializingCamera) return;
    _isInitializingCamera = true;
    setState(() => _state = _CamState.initializing);

    try {
      final disposal = _controllerDisposal;
      _controllerDisposal = Future<void>.value();
      await disposal;

      if (!mounted) return;

      _cameras = await availableCameras();

      if (_cameras.isEmpty) {
        await _retryCameraInitialization(
          'Tidak ada kamera yang tersedia pada perangkat ini.',
        );
        _isInitializingCamera = false;
        return;
      }

      final frontCameraIndex = _cameras.indexWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
      );
      if (frontCameraIndex == -1) {
        await _retryCameraInitialization(
          'Kamera depan tidak tersedia pada perangkat ini.',
        );
        _isInitializingCamera = false;
        return;
      }

      // Dispose controller lama jika ada
      await _ctrl?.dispose();
      _ctrl = null;

      _camIndex = frontCameraIndex;

      final ctrl = CameraController(
        _cameras[_camIndex],
        ResolutionPreset.high,
        enableAudio: false,
      );
      _ctrl = ctrl;

      await ctrl.initialize();

      // Set flash – beberapa perangkat tidak support, tangkap error-nya
      try {
        await ctrl.setFlashMode(_flash);
      } catch (_) {
        // Flash tidak didukung perangkat, abaikan
      }

      if (mounted) setState(() => _state = _CamState.ready);
      _initializationAttempt = 0;
      _isInitializingCamera = false;
    } on CameraException catch (e) {
      _isInitializingCamera = false;
      await _retryCameraInitialization(_friendlyCameraError(e));
    } catch (e) {
      if (!mounted) return;
      _isInitializingCamera = false;
      await _retryCameraInitialization(
        context.tr('Gagal membuka kamera: {error}', {'error': e}),
      );
    }
  }

  Future<void> _retryCameraInitialization(String errorMessage) async {
    if (!mounted) return;

    if (_initializationAttempt < 8) {
      _initializationAttempt++;
      await Future<void>.delayed(
        Duration(milliseconds: 300 * _initializationAttempt),
      );
      if (mounted) await _initCamera();
      return;
    }

    _initializationAttempt = 0;
    setState(() {
      _state = _CamState.error;
      _errorMsg = errorMessage;
    });
  }

  String _friendlyCameraError(CameraException e) {
    switch (e.code) {
      case 'CameraAccessDenied':
      case 'cameraPermission':
        return 'Izin kamera ditolak. Coba lagi atau aktifkan di Pengaturan.';
      case 'AudioAccessDenied':
        return 'Izin mikrofon ditolak (audio kamera).';
      default:
        return context.tr('Error kamera [{code}]: {description}', {
          'code': e.code,
          'description': e.description ?? '',
        });
    }
  }

  // ── Aksi kamera ────────────────────────────────────────────────────────
  Future<void> _takePhoto() async {
    final ctrl = _ctrl;
    if (ctrl == null || !ctrl.value.isInitialized || _takingPhoto) return;
    if (_state != _CamState.ready) return;

    HapticFeedback.heavyImpact();
    setState(() => _takingPhoto = true);

    try {
      final xfile = await ctrl.takePicture();
      final sourceFile = File(xfile.path);

      // Simpan ke direktori dokumen aplikasi (permanen)
      final dir = await getApplicationDocumentsDirectory();
      final destDir = Directory(p.join(dir.path, 'kalcerun_photos'));
      await destDir.create(recursive: true);
      final fileName = 'IMG_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final dest = File(p.join(destDir.path, fileName));
      await sourceFile.copy(dest.path);

      if (mounted) {
        setState(() {
          _captured.add(dest);
          _takingPhoto = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr('Foto {count} tersimpan ✓', {
                'count': _captured.length,
              }),
            ),
            duration: const Duration(seconds: 1),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on CameraException catch (e) {
      if (mounted) {
        setState(() => _takingPhoto = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr('Gagal memotret: {error}', {
                'error': e.description ?? e.code,
              }),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _takingPhoto = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.tr('Gagal memotret: {error}', {'error': e})),
          ),
        );
      }
    }
  }

  void _cycleFlash() {
    HapticFeedback.selectionClick();
    const modes = [FlashMode.auto, FlashMode.always, FlashMode.off];
    final next = modes[(modes.indexOf(_flash) + 1) % modes.length];
    setState(() => _flash = next);
    try {
      _ctrl?.setFlashMode(next);
    } catch (_) {}
  }

  void _removeCapture(int i) {
    HapticFeedback.selectionClick();
    setState(() => _captured.removeAt(i));
  }

  void _done() => Navigator.pop(context, _captured);

  // ── UI helpers ─────────────────────────────────────────────────────────
  IconData get _flashIcon {
    switch (_flash) {
      case FlashMode.always:
        return Icons.flash_on_rounded;
      case FlashMode.off:
        return Icons.flash_off_rounded;
      default:
        return Icons.flash_auto_rounded;
    }
  }

  String get _flashLabel {
    switch (_flash) {
      case FlashMode.always:
        return context.tr('Nyala');
      case FlashMode.off:
        return context.tr('Mati');
      default:
        return context.tr('Otomatis');
    }
  }

  // ── Build ───────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(backgroundColor: Colors.black, body: _buildBody());
  }

  Widget _buildBody() {
    switch (_state) {
      case _CamState.requestingPermission:
      case _CamState.initializing:
        return _buildLoading();
      case _CamState.permissionDenied:
        return _buildPermissionDenied(openSettings: false);
      case _CamState.permissionDeniedPermanently:
        return _buildPermissionDenied(openSettings: true);
      case _CamState.error:
        return _buildError();
      case _CamState.ready:
        return _buildCamera();
    }
  }

  // ── State screens ──────────────────────────────────────────────────────
  Widget _buildLoading() {
    return Stack(
      children: [
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 16),
              Text(
                context.tr('Mempersiapkan kamera…'),
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        _backButton(),
      ],
    );
  }

  Widget _buildPermissionDenied({required bool openSettings}) {
    return Stack(
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.no_photography_outlined,
                  size: 72,
                  color: Colors.white54,
                ),
                const SizedBox(height: 20),
                Text(
                  context.tr(_errorMsg),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 15),
                ),
                const SizedBox(height: 28),
                if (openSettings)
                  ElevatedButton.icon(
                    onPressed: () async {
                      await openAppSettings();
                    },
                    icon: const Icon(Icons.settings_outlined),
                    label: Text(context.tr('Buka Pengaturan')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: _bootstrap,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(context.tr('Izinkan Kamera')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        _backButton(),
      ],
    );
  }

  Widget _buildError() {
    return Stack(
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.no_photography_outlined,
                  size: 64,
                  color: Colors.white54,
                ),
                const SizedBox(height: 16),
                Text(
                  context.tr(_errorMsg),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _bootstrap,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(context.tr('Coba Lagi')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        _backButton(),
      ],
    );
  }

  Widget _buildCamera() {
    final size = MediaQuery.of(context).size;
    final ctrl = _ctrl!;
    final preview = _CameraPreviewFit(controller: ctrl);

    return SizedBox.expand(
      child: Stack(
        children: [
          // ── Preview ───────────────────────────────────────────────────
          Positioned.fill(child: preview),

          // ── Top bar ───────────────────────────────────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  _CircleBtn(
                    onTap: () => Navigator.pop(context, _captured),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const Spacer(),
                  _CircleBtn(
                    onTap: _cycleFlash,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_flashIcon, color: Colors.white, size: 20),
                        Text(
                          _flashLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Bottom controls ───────────────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.80),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Strip thumbnail
                    if (_captured.isNotEmpty) ...[
                      SizedBox(
                        height: 72,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _captured.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 6),
                          itemBuilder: (_, i) => Stack(
                            children: [
                              GestureDetector(
                                onLongPress: () => _removeCapture(i),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.file(
                                    _captured[i],
                                    width: 72,
                                    height: 72,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      width: 72,
                                      height: 72,
                                      color: Colors.grey[800],
                                      child: const Icon(
                                        Icons.image,
                                        color: Colors.white54,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: GestureDetector(
                                  onTap: () => _removeCapture(i),
                                  child: Container(
                                    width: 20,
                                    height: 20,
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Baris: Selesai | Shutter | Spacer
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Tombol Selesai
                        GestureDetector(
                          onTap: _captured.isNotEmpty ? _done : null,
                          child: AnimatedOpacity(
                            opacity: _captured.isNotEmpty ? 1.0 : 0.35,
                            duration: const Duration(milliseconds: 200),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.check_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _captured.isEmpty
                                        ? context.tr('Selesai')
                                        : context.tr('Pakai {count} foto', {
                                            'count': _captured.length,
                                          }),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Shutter
                        GestureDetector(
                          onTap: _takePhoto,
                          child: AnimatedScale(
                            scale: _takingPhoto ? 0.86 : 1.0,
                            duration: const Duration(milliseconds: 90),
                            child: Container(
                              width: 74,
                              height: 74,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3.5,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(5),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 90),
                                  decoration: BoxDecoration(
                                    color: _takingPhoto
                                        ? Colors.grey[300]
                                        : Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Spacer kanan (counter foto)
                        SizedBox(
                          width: size.width * 0.24,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              _captured.isEmpty
                                  ? ''
                                  : context.tr('{count} foto', {
                                      'count': _captured.length,
                                    }),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Tombol back universal (muncul di semua state)
  Widget _backButton() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Align(
          alignment: Alignment.topLeft,
          child: _CircleBtn(
            onTap: () => Navigator.pop(context, _captured),
            child: const Icon(
              Icons.arrow_back_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Enum state kamera ──────────────────────────────────────────────────────
enum _CamState {
  requestingPermission,
  initializing,
  permissionDenied,
  permissionDeniedPermanently,
  error,
  ready,
}

// ── Preview yang proporsional (tidak terdistorsi) ──────────────────────────
class _CameraPreviewFit extends StatelessWidget {
  final CameraController controller;
  const _CameraPreviewFit({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<CameraValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final orientation = value.deviceOrientation;
        final isLandscape =
            orientation == DeviceOrientation.landscapeLeft ||
            orientation == DeviceOrientation.landscapeRight;
        final previewAspectRatio = isLandscape
            ? value.aspectRatio
            : 1 / value.aspectRatio;

        return LayoutBuilder(
          builder: (context, constraints) {
            final viewportAspectRatio =
                constraints.maxWidth / constraints.maxHeight;
            final previewWidth = previewAspectRatio > viewportAspectRatio
                ? constraints.maxHeight * previewAspectRatio
                : constraints.maxWidth;
            final previewHeight = previewAspectRatio > viewportAspectRatio
                ? constraints.maxHeight
                : constraints.maxWidth / previewAspectRatio;

            return ClipRect(
              child: OverflowBox(
                alignment: Alignment.center,
                minWidth: previewWidth,
                maxWidth: previewWidth,
                minHeight: previewHeight,
                maxHeight: previewHeight,
                child: CameraPreview(controller),
              ),
            );
          },
        );
      },
    );
  }
}

// ── Tombol bulat overlay ───────────────────────────────────────────────────
class _CircleBtn extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;
  const _CircleBtn({required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.50),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: child,
      ),
    );
  }
}

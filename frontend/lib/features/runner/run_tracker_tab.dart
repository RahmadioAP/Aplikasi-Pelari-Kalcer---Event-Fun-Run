import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';

enum _RunStatus { ready, running, paused, finished }

class RunTrackerTab extends StatefulWidget {
  final bool active;

  const RunTrackerTab({super.key, required this.active});

  @override
  State<RunTrackerTab> createState() => _RunTrackerTabState();
}

class _RunTrackerTabState extends State<RunTrackerTab> {
  static const _fallbackCenter = LatLng(3.5952, 98.6722);
  static const _maxRouteAccuracyMeters = 35.0;
  static const _maxDisplayAccuracyMeters = 100.0;
  static const _maxStartAccuracyMeters = 50.0;
  static const _mapAttribution = '© OpenStreetMap contributors';

  final _mapController = MapController();
  final _stopwatch = Stopwatch();
  final List<LatLng> _route = [];
  final LocationSettings _locationSettings = _createLocationSettings();
  StreamSubscription<Position>? _positionSubscription;
  Timer? _elapsedTicker;
  _RunStatus _status = _RunStatus.ready;
  Duration _elapsed = Duration.zero;
  double _distanceMeters = 0;
  LatLng? _currentLocation;
  double _currentHeadingDegrees = 0;
  bool _isStarting = false;
  bool _isLocating = false;

  bool get _isTracking =>
      _status == _RunStatus.running || _status == _RunStatus.paused;

  static LocationSettings _createLocationSettings({Duration? timeLimit}) {
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 1),
        maxUpdateAge: Duration.zero,
        timeLimit: timeLimit,
      ),
      TargetPlatform.iOS || TargetPlatform.macOS => AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
        activityType: ActivityType.fitness,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: false,
        timeLimit: timeLimit,
      ),
      _ => LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
        timeLimit: timeLimit,
      ),
    };
  }

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _locateCurrentUser();
      });
    }
  }

  @override
  void didUpdateWidget(covariant RunTrackerTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      _locateCurrentUser();
    }
  }

  Future<bool> _ensureLocationAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!mounted) return false;
      _showMessage(
        context.tr(
          'Aktifkan layanan lokasi untuk menampilkan posisi dan merekam lari.',
        ),
      );
      return false;
    }
    if (!mounted) return false;

    var permission = await Geolocator.checkPermission();
    if (!mounted) return false;
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (!mounted) return false;
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _showMessage(context.tr('Izin lokasi diperlukan untuk melihat posisi.'));
      return false;
    }
    return true;
  }

  Future<void> _locateCurrentUser() async {
    if (_isLocating || !mounted) return;
    setState(() => _isLocating = true);
    try {
      if (!await _ensureLocationAccess()) return;

      final position = await Geolocator.getCurrentPosition(
        locationSettings: _createLocationSettings(
          timeLimit: const Duration(seconds: 20),
        ),
      );
      if (!mounted || _status == _RunStatus.running) return;

      final point = LatLng(position.latitude, position.longitude);
      setState(() {
        _currentLocation = point;
        if (position.heading >= 0 && position.heading < 360) {
          _currentHeadingDegrees = position.heading;
        }
        if (_status == _RunStatus.running && _route.isEmpty) {
          _route.add(point);
        }
      });
      _mapController.move(point, 16);
    } on MissingPluginException {
      if (mounted) {
        _showMessage(
          context.tr(
            'Komponen GPS belum aktif. Jalankan ulang aplikasi dengan build terbaru.',
          ),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          context.tr('Gagal mendapatkan lokasi: {error}', {
            'error': error.toString(),
          }),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _startRun() async {
    if (_isStarting) return;
    setState(() => _isStarting = true);
    try {
      if (!await _ensureLocationAccess()) return;
      if (!mounted) return;
      final initialPosition = await Geolocator.getCurrentPosition(
        locationSettings: _createLocationSettings(
          timeLimit: const Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      if (initialPosition.accuracy > _maxStartAccuracyMeters) {
        _showMessage(
          context.tr(
            'GPS belum cukup akurat (±{accuracy} m). Tunggu di area terbuka lalu coba lagi.',
            {'accuracy': initialPosition.accuracy.round()},
          ),
        );
        return;
      }

      final startPoint = LatLng(
        initialPosition.latitude,
        initialPosition.longitude,
      );
      _stopwatch
        ..reset()
        ..start();
      setState(() {
        _route
          ..clear()
          ..add(startPoint);
        _currentLocation = startPoint;
        _currentHeadingDegrees =
            initialPosition.heading >= 0 && initialPosition.heading < 360
            ? initialPosition.heading
            : 0;
        _distanceMeters = 0;
        _elapsed = Duration.zero;
        _status = _RunStatus.running;
      });
      _mapController.move(startPoint, 17);
      _startElapsedTicker();
      _listenForPositions();
    } on MissingPluginException {
      if (mounted) {
        _showMessage(
          context.tr(
            'Komponen GPS belum aktif. Jalankan ulang aplikasi dengan build terbaru.',
          ),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          context.tr('Gagal mendapatkan lokasi: {error}', {
            'error': error.toString(),
          }),
        );
      }
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  void _listenForPositions() {
    _positionSubscription =
        Geolocator.getPositionStream(
          locationSettings: _locationSettings,
        ).listen(
          _recordPosition,
          onError: (Object error) {
            if (!mounted) return;
            _stopwatch.stop();
            _elapsedTicker?.cancel();
            setState(() => _status = _RunStatus.paused);
            _showMessage(
              context.tr('Pelacakan GPS terhenti: {error}', {
                'error': error.toString(),
              }),
            );
          },
        );
  }

  void _recordPosition(Position position) {
    if (!mounted || _status != _RunStatus.running) return;
    final point = LatLng(position.latitude, position.longitude);
    final previous = _route.isEmpty ? null : _route.last;
    final segmentMeters = previous == null
        ? 0
        : _distanceBetween(previous, point);

    if (position.accuracy > _maxDisplayAccuracyMeters) return;
    final canRecordRoute =
        position.accuracy <= _maxRouteAccuracyMeters && segmentMeters <= 100;

    setState(() {
      if (canRecordRoute && (previous == null || segmentMeters >= 2)) {
        _route.add(point);
        _distanceMeters += segmentMeters;
        if (previous != null) {
          _currentHeadingDegrees = _bearingBetween(previous, point);
        } else if (position.speed >= 0.5 &&
            position.heading >= 0 &&
            position.heading < 360) {
          _currentHeadingDegrees = position.heading;
        }
      } else if (position.speed >= 0.5 &&
          position.heading >= 0 &&
          position.heading < 360) {
        _currentHeadingDegrees = position.heading;
      }
      _currentLocation = point;
    });
    _mapController.move(point, 17);
  }

  double _bearingBetween(LatLng first, LatLng second) {
    final firstLatitude = _degreesToRadians(first.latitude);
    final secondLatitude = _degreesToRadians(second.latitude);
    final longitudeDelta = _degreesToRadians(
      second.longitude - first.longitude,
    );
    final y = math.sin(longitudeDelta) * math.cos(secondLatitude);
    final x =
        math.cos(firstLatitude) * math.sin(secondLatitude) -
        math.sin(firstLatitude) *
            math.cos(secondLatitude) *
            math.cos(longitudeDelta);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  double _distanceBetween(LatLng first, LatLng second) {
    const earthRadiusMeters = 6371000.0;
    final firstLatitude = _degreesToRadians(first.latitude);
    final secondLatitude = _degreesToRadians(second.latitude);
    final latitudeDelta = _degreesToRadians(second.latitude - first.latitude);
    final longitudeDelta = _degreesToRadians(
      second.longitude - first.longitude,
    );
    final haversine =
        math.sin(latitudeDelta / 2) * math.sin(latitudeDelta / 2) +
        math.cos(firstLatitude) *
            math.cos(secondLatitude) *
            math.sin(longitudeDelta / 2) *
            math.sin(longitudeDelta / 2);
    return earthRadiusMeters *
        2 *
        math.atan2(math.sqrt(haversine), math.sqrt(1 - haversine));
  }

  double _degreesToRadians(double degrees) => degrees * math.pi / 180;

  void _startElapsedTicker() {
    _elapsedTicker?.cancel();
    _elapsedTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _status != _RunStatus.running) return;
      setState(() => _elapsed = _stopwatch.elapsed);
    });
  }

  Future<void> _pauseRun() async {
    _stopwatch.stop();
    _elapsedTicker?.cancel();
    await _positionSubscription?.cancel();
    if (!mounted) return;
    setState(() {
      _elapsed = _stopwatch.elapsed;
      _status = _RunStatus.paused;
    });
  }

  void _resumeRun() {
    _stopwatch.start();
    setState(() => _status = _RunStatus.running);
    _startElapsedTicker();
    _listenForPositions();
  }

  Future<void> _finishRun() async {
    _stopwatch.stop();
    _elapsedTicker?.cancel();
    await _positionSubscription?.cancel();
    if (!mounted) return;
    setState(() {
      _elapsed = _stopwatch.elapsed;
      _status = _RunStatus.finished;
    });
  }

  void _resetRun() {
    _stopwatch.reset();
    setState(() {
      _route.clear();
      _distanceMeters = 0;
      _elapsed = Duration.zero;
      _status = _RunStatus.ready;
    });
    _mapController.move(_fallbackCenter, 13);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _durationText(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  String _distanceText() => (_distanceMeters / 1000).toStringAsFixed(2);

  String _paceText() {
    if (_distanceMeters < 10) return '--:--';
    final secondsPerKm = _elapsed.inSeconds / (_distanceMeters / 1000);
    final pace = Duration(seconds: secondsPerKm.round());
    return '${pace.inMinutes}:${pace.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  }

  String _statusText(BuildContext context) => switch (_status) {
    _RunStatus.ready => context.tr('Siap berlari'),
    _RunStatus.running => context.tr('Sedang berlari'),
    _RunStatus.paused => context.tr('Dijeda'),
    _RunStatus.finished => context.tr('Lari selesai'),
  };

  Color _statusColor(BuildContext context) => switch (_status) {
    _RunStatus.running || _RunStatus.finished => AppColors.success,
    _RunStatus.paused => AppColors.primary,
    _RunStatus.ready => AppColors.mutedOf(context),
  };

  String _statusDescription(BuildContext context) => switch (_status) {
    _RunStatus.ready => context.tr(
      'Mulai lari untuk merekam waktu dan rute GPS.',
    ),
    _RunStatus.running => context.tr(
      'Lari sedang direkam. Kamu bisa menjeda atau menyelesaikan sesi.',
    ),
    _RunStatus.paused => context.tr(
      'Sesi dijeda. Waktu dan rute akan berlanjut saat kamu melanjutkan.',
    ),
    _RunStatus.finished => context.tr(
      'Sesi lari selesai. Mulai sesi baru jika ingin berlari lagi.',
    ),
  };

  Future<void> _showStatusPopup() async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.48),
      transitionDuration: const Duration(milliseconds: 420),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        void closeAndRun(VoidCallback action) {
          Navigator.of(dialogContext).pop();
          action();
        }

        final canFinish =
            _status == _RunStatus.running || _status == _RunStatus.paused;

        final accent = _statusColor(context);
        final statusIcon = switch (_status) {
          _RunStatus.ready => Icons.directions_run_rounded,
          _RunStatus.running => Icons.pause_circle_outline_rounded,
          _RunStatus.paused => Icons.play_circle_outline_rounded,
          _RunStatus.finished => Icons.flag_rounded,
        };
        final primaryColor = _status == _RunStatus.running
            ? AppColors.success
            : AppColors.primary;

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: Material(
                color: AppColors.surfaceOf(dialogContext),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              accent,
                              Color.lerp(accent, Colors.black, 0.15)!,
                            ],
                          ),
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              right: -44,
                              top: -76,
                              child: Container(
                                width: 184,
                                height: 184,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                22,
                                22,
                                14,
                                24,
                              ),
                              child: Row(
                                children: [
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 280),
                                    switchInCurve: Curves.easeOutBack,
                                    switchOutCurve: Curves.easeIn,
                                    transitionBuilder: (child, animation) =>
                                        ScaleTransition(
                                          scale: animation,
                                          child: FadeTransition(
                                            opacity: animation,
                                            child: child,
                                          ),
                                        ),
                                    child: Container(
                                      key: ValueKey(_status),
                                      width: 58,
                                      height: 58,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.18,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.26,
                                          ),
                                        ),
                                      ),
                                      child: Icon(
                                        statusIcon,
                                        key: ValueKey('icon-$_status'),
                                        color: Colors.white,
                                        size: 30,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.tr('STATUS LARI'),
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.78,
                                            ),
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.4,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        AnimatedSwitcher(
                                          duration: const Duration(
                                            milliseconds: 220,
                                          ),
                                          transitionBuilder:
                                              (child, animation) =>
                                                  FadeTransition(
                                                    opacity: animation,
                                                    child: SlideTransition(
                                                      position: Tween<Offset>(
                                                        begin: const Offset(
                                                          0,
                                                          0.2,
                                                        ),
                                                        end: Offset.zero,
                                                      ).animate(animation),
                                                      child: child,
                                                    ),
                                                  ),
                                          child: Text(
                                            _statusText(context),
                                            key: ValueKey('title-$_status'),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 20,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: context.tr('Tutup'),
                                    onPressed: () =>
                                        Navigator.of(dialogContext).pop(),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _statusDescription(context),
                              style: TextStyle(
                                color: AppColors.mutedOf(dialogContext),
                                height: 1.45,
                                fontSize: 14,
                              ),
                            ),
                            if (_isTracking ||
                                _status == _RunStatus.finished) ...[
                              const SizedBox(height: 20),
                              Row(
                                children: [
                                  Expanded(
                                    child: _StatusMetric(
                                      icon: Icons.timer_outlined,
                                      label: context.tr('WAKTU'),
                                      value: _durationText(_elapsed),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _StatusMetric(
                                      icon: Icons.route_outlined,
                                      label: context.tr('JARAK'),
                                      value: '${_distanceText()} km',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 22),
                            FilledButton.icon(
                              onPressed: () => closeAndRun(switch (_status) {
                                _RunStatus.ready => _startRun,
                                _RunStatus.running => _pauseRun,
                                _RunStatus.paused => _resumeRun,
                                _RunStatus.finished => _resetRun,
                              }),
                              icon: Icon(switch (_status) {
                                _RunStatus.ready => Icons.play_arrow_rounded,
                                _RunStatus.running => Icons.pause_rounded,
                                _RunStatus.paused => Icons.play_arrow_rounded,
                                _RunStatus.finished => Icons.replay_rounded,
                              }),
                              label: Text(switch (_status) {
                                _RunStatus.ready => context.tr('Mulai lari'),
                                _RunStatus.running => context.tr('Jeda'),
                                _RunStatus.paused => context.tr('Lanjutkan'),
                                _RunStatus.finished => context.tr('Lari lagi'),
                              }),
                              style: FilledButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(52),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                textStyle: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (canFinish) ...[
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () => closeAndRun(_finishRun),
                                  icon: const Icon(Icons.stop_rounded),
                                  label: Text(context.tr('Selesai')),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.dangerOf(
                                      dialogContext,
                                    ),
                                    minimumSize: const Size.fromHeight(50),
                                    side: BorderSide(
                                      color: AppColors.lineOf(dialogContext),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Center(
                              child: TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(),
                                child: Text(context.tr('Tutup')),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final easedAnimation = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic,
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: animation,
                  builder: (context, _) => BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: (1 - animation.value) * 5,
                      sigmaY: (1 - animation.value) * 5,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
            Center(
              child: FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.08),
                    end: Offset.zero,
                  ).animate(easedAnimation),
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.92,
                      end: 1,
                    ).animate(easedAnimation),
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _elapsedTicker?.cancel();
    _positionSubscription?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentPoint = _currentLocation;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('Lari Saya'),
                        style: TextStyle(
                          color: AppColors.inkOf(context),
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr('Rekam rute dan progres larimu'),
                        style: TextStyle(color: AppColors.mutedOf(context)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeInOutCubic,
                height: _isTracking ? 420 : 330,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: FlutterMap(
                        mapController: _mapController,
                        options: const MapOptions(
                          initialCenter: _fallbackCenter,
                          initialZoom: 13,
                          interactionOptions: InteractionOptions(
                            flags: InteractiveFlag.all,
                          ),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.pelariKalcer.app',
                          ),
                          if (_route.length > 1)
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: _route,
                                  color: AppColors.primary,
                                  strokeWidth: 5,
                                  borderColor: Colors.white,
                                  borderStrokeWidth: 2,
                                ),
                              ],
                            ),
                          if (currentPoint != null)
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: currentPoint,
                                  width: 36,
                                  height: 36,
                                  child: Transform.rotate(
                                    angle: _degreesToRadians(
                                      _currentHeadingDegrees,
                                    ),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: AppColors.primary,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 3,
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x33000000),
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.navigation_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          RichAttributionWidget(
                            attributions: const [
                              TextSourceAttribution(_mapAttribution),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (_isTracking)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: _buildRunMetrics(context, floating: true),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.lineOf(context)),
              ),
              child: Row(
                children: [
                  Icon(
                    currentPoint == null
                        ? Icons.gps_not_fixed_rounded
                        : _status == _RunStatus.running
                        ? Icons.gps_fixed_rounded
                        : Icons.location_on_outlined,
                    size: 18,
                    color: currentPoint == null
                        ? AppColors.mutedOf(context)
                        : _status == _RunStatus.running
                        ? AppColors.success
                        : AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      currentPoint == null
                          ? _isLocating
                                ? context.tr('Mencari lokasi GPS...')
                                : context.tr('Lokasi GPS belum tersedia')
                          : _status == _RunStatus.running
                          ? context.tr('GPS LIVE')
                          : context.tr('GPS terhubung'),
                      style: TextStyle(
                        color: AppColors.inkOf(context),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (currentPoint == null && !_isLocating)
                    TextButton(
                      onPressed: _locateCurrentUser,
                      child: Text(context.tr('Coba lagi')),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (!_isTracking) _buildRunMetrics(context),
            const SizedBox(height: 18),
            _buildControls(context),
            if (!_isTracking) ...[
              const SizedBox(height: 14),
              Text(
                context.tr(
                  'Lokasi digunakan untuk merekam rute lari selama sesi berlangsung.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.mutedOf(context),
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRunMetrics(BuildContext context, {bool floating = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.lineOf(context)),
        boxShadow: floating
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: _RunMetric(
              title: context.tr('WAKTU'),
              value: _durationText(_elapsed),
              unit: '',
            ),
          ),
          _MetricDivider(),
          Expanded(
            child: _RunMetric(
              title: context.tr('JARAK'),
              value: _distanceText(),
              unit: 'km',
            ),
          ),
          _MetricDivider(),
          Expanded(
            child: _RunMetric(
              title: context.tr('PACE'),
              value: _paceText(),
              unit: '/km',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControls(BuildContext context) {
    final primaryLabel = switch (_status) {
      _RunStatus.ready => context.tr('Mulai lari'),
      _RunStatus.running => context.tr('Jeda'),
      _RunStatus.paused => context.tr('Lanjutkan'),
      _RunStatus.finished => context.tr('Lari lagi'),
    };
    final visiblePrimaryLabel = _isStarting
        ? context.tr('Menyiapkan GPS…')
        : primaryLabel;
    final primaryIcon = switch (_status) {
      _RunStatus.ready => Icons.play_arrow_rounded,
      _RunStatus.running => Icons.pause_rounded,
      _RunStatus.paused => Icons.play_arrow_rounded,
      _RunStatus.finished => Icons.replay_rounded,
    };

    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: _isStarting
                ? null
                : switch (_status) {
                    _RunStatus.ready => _startRun,
                    _RunStatus.running => _pauseRun,
                    _RunStatus.paused => _resumeRun,
                    _RunStatus.finished => _resetRun,
                  },
            icon: _isStarting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(primaryIcon),
            label: Text(visiblePrimaryLabel),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        if (_isTracking) ...[
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: _finishRun,
            icon: const Icon(Icons.stop_rounded),
            label: Text(context.tr('Selesai')),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.dangerOf(context),
              minimumSize: const Size(0, 54),
              side: BorderSide(color: AppColors.lineOf(context)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatusMetric extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatusMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.innerSurfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lineOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: AppColors.mutedOf(context),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: AppColors.inkOf(context),
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RunMetric extends StatelessWidget {
  final String title;
  final String value;
  final String unit;

  const _RunMetric({
    required this.title,
    required this.value,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          title,
          style: TextStyle(
            color: AppColors.mutedOf(context),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 7),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: AppColors.inkOf(context),
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 3),
                Text(
                  unit,
                  style: TextStyle(
                    color: AppColors.mutedOf(context),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Container(height: 42, width: 1, color: AppColors.lineOf(context));
}

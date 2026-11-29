import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/user_model.dart';
import '../../data/repo/auth_repository.dart';
import '../../data/repo/pelari_kalcer_repository.dart';
import '../app_routes.dart';
import '../photographer/photographer_cubit.dart';
import '../runner/my_photos_screen.dart';
import '../runner/runner_cubits.dart';

class ProfileTab extends StatefulWidget {
  final SessionUser user;
  final ValueChanged<SessionUser>? onProfileUpdated;

  const ProfileTab({super.key, required this.user, this.onProfileUpdated});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab>
    with SingleTickerProviderStateMixin {
  static const _prefNotify = 'pk_notify_event';

  late final AnimationController _animCtrl;
  bool _avatarPressed = false;
  bool _copiedEmail = false;
  bool _notifyEvent = true;
  int? _purchasedCount;
  late String _displayName;
  String? _profileImagePath;

  SessionUser get _profileUser => SessionUser(
    email: widget.user.email,
    name: _displayName,
    role: widget.user.role,
    profileImagePath: _profileImagePath,
  );

  @override
  void initState() {
    super.initState();
    _displayName = widget.user.name;
    _profileImagePath = widget.user.profileImagePath;
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();
    _loadPrefs();
    _loadPurchasedCount();
  }

  @override
  void didUpdateWidget(covariant ProfileTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.name != widget.user.name) {
      _displayName = widget.user.name;
    }
    if (oldWidget.user.profileImagePath != widget.user.profileImagePath) {
      _profileImagePath = widget.user.profileImagePath;
    }
  }

  Future<void> _editName() async {
    final auth = context.read<AuthRepository>();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _EditProfileNameDialog(initialName: _displayName),
    );
    if (name == null || name == _displayName || !mounted) return;

    try {
      await auth.updateProfile(email: widget.user.email, name: name);
      if (!mounted) return;
      setState(() => _displayName = name);
      widget.onProfileUpdated?.call(_profileUser);
      showSnack(context, context.tr('Profil berhasil diperbarui'));
    } catch (error) {
      if (!mounted) return;
      showSnack(
        context,
        context.tr('Gagal memperbarui profil: {error}', {'error': error}),
        error: true,
      );
    }
  }

  Future<void> _changeProfilePhoto() async {
    final auth = context.read<AuthRepository>();
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (picked == null || !mounted) return;

      final documents = await getApplicationDocumentsDirectory();
      final profileDirectory = Directory(
        path.join(documents.path, 'profile_photos'),
      );
      await profileDirectory.create(recursive: true);
      final extension = path.extension(picked.path);
      final filename =
          'profile_${widget.user.email.hashCode}_${DateTime.now().millisecondsSinceEpoch}'
          '${extension.isEmpty ? '.jpg' : extension}';
      final savedFile = await File(
        picked.path,
      ).copy(path.join(profileDirectory.path, filename));

      await auth.updateProfile(
        email: widget.user.email,
        name: _displayName,
        profileImagePath: savedFile.path,
      );
      if (!mounted) return;
      setState(() => _profileImagePath = savedFile.path);
      widget.onProfileUpdated?.call(_profileUser);
      showSnack(context, context.tr('Profil berhasil diperbarui'));
    } catch (error) {
      if (!mounted) return;
      showSnack(
        context,
        context.tr('Gagal memperbarui profil: {error}', {'error': error}),
        error: true,
      );
    }
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _notifyEvent = prefs.getBool(_prefNotify) ?? true;
      });
    } catch (_) {
      // Abaikan bila SharedPreferences tidak tersedia di environment test.
    }
  }

  Future<void> _loadPurchasedCount() async {
    if (widget.user.isPhotographer) return;
    try {
      final repo = context.read<PelariKalcerRepository>();
      final photos = await repo.getPurchasedPhotos(widget.user.email);
      if (mounted) setState(() => _purchasedCount = photos.length);
    } catch (_) {
      // Abaikan bila repository tidak tersedia di tree.
    }
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Widget _staggered(double start, double end, Widget child) {
    final fade = CurvedAnimation(
      parent: _animCtrl,
      curve: Interval(start, end, curve: Curves.easeOut),
    );
    final slide = Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _animCtrl,
            curve: Interval(start, end, curve: Curves.easeOutCubic),
          ),
        );
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: child),
    );
  }

  T? _maybeWatch<T extends StateStreamableSource<Object?>>(
    BuildContext context,
  ) {
    try {
      return context.watch<T>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _copyText(String value, {bool isEmail = false}) async {
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    if (isEmail) {
      setState(() => _copiedEmail = true);
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => _copiedEmail = false);
      });
    } else {
      showSnack(context, context.tr('Disalin: {value}', {'value': value}));
    }
  }

  void _showMemberCard() {
    HapticFeedback.selectionClick();
    final user = _profileUser;
    final memberCode =
        'PK-${user.isOrganizer
            ? 'ORG'
            : user.isPhotographer
            ? 'FG'
            : 'RN'}-${user.email.hashCode.abs().toString().padLeft(6, '0').substring(0, 6)}';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(ctx),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.lineOf(ctx)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lineOf(ctx),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppColors.isDark(ctx)
                          ? const [Color(0xFF1F1F23), Color(0xFF111113)]
                          : const [AppColors.ink, Color(0xFF1E3461)],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: AppColors.isDark(ctx)
                        ? Border.all(color: AppColors.darkLine)
                        : null,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            context.tr(
                              user.isOrganizer
                                  ? 'PENYELENGGARA'
                                  : user.isPhotographer
                                  ? 'FOTOGRAFER'
                                  : 'PELARI KALCER',
                            ),
                            style: const TextStyle(
                              color: Color(0xFFFF8A5B),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            memberCode,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: QrImageView(
                          data:
                              'pelarikalcer://member/${user.email}?id=$memberCode',
                          version: QrVersions.auto,
                          size: 152,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: AppColors.ink,
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        user.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          side: BorderSide(color: AppColors.lineOf(ctx)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _copyText(memberCode);
                        },
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: Text(
                          context.tr('Salin ID'),
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          context.tr('Tutup'),
                          style: TextStyle(fontWeight: FontWeight.w700),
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
    );
  }

  Future<void> _logout() async {
    HapticFeedback.selectionClick();
    final session = context.read<SessionRepository>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          context.tr('Keluar dari akun?'),
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          context.tr(
            'Kamu perlu masuk kembali untuk mengakses tiket dan fotomu.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('Batal')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('Keluar')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await session.logout();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.splash,
        (_) => false,
      );
    }
  }

  Widget _buildUnifiedStatsBar(SessionUser user) {
    if (user.isOrganizer) {
      return _UnifiedStatsBar(
        items: [
          _StatBarItem(value: '—', label: context.tr('Event'), onTap: () {}),
          _StatBarItem(value: '—', label: context.tr('Peserta'), onTap: () {}),
          _StatBarItem(
            value: '—',
            label: context.tr('Pendapatan'),
            accent: AppColors.success,
            onTap: () {},
          ),
        ],
      );
    }

    if (user.isPhotographer) {
      final photoCubit = _maybeWatch<PhotographerCubit>(context);
      final dash = photoCubit?.state.data;
      final uploaded = dash != null ? '${dash.stats.totalPhotos}' : '—';
      final sold = dash != null ? '${dash.stats.totalSold}' : '—';
      final revenue = dash != null ? context.money(dash.stats.netRevenue) : '—';

      return _UnifiedStatsBar(
        items: [
          _StatBarItem(
            value: uploaded,
            label: 'Foto',
            onTap: () => showSnack(
              context,
              context.tr('Total foto diunggah: {count}', {'count': uploaded}),
            ),
          ),
          _StatBarItem(
            value: sold,
            label: 'Terjual',
            onTap: () => showSnack(
              context,
              context.tr('Total foto terjual: {count}', {'count': sold}),
            ),
          ),
          _StatBarItem(
            value: revenue,
            label: 'Pendapatan',
            accent: AppColors.success,
            onTap: () => showSnack(
              context,
              context.tr('Pendapatan bersih: {amount}', {'amount': revenue}),
            ),
          ),
        ],
      );
    }

    final ticketsCubit = _maybeWatch<TicketsCubit>(context);
    final regs = ticketsCubit?.state.data;
    final eventCount = regs != null ? '${regs.length}' : '—';
    final latestBib = (regs != null && regs.isNotEmpty) ? regs.first.bib : '—';
    final photoCount = _purchasedCount != null ? '$_purchasedCount' : '—';

    return _UnifiedStatsBar(
      items: [
        _StatBarItem(
          value: eventCount,
          label: 'Tiket',
          onTap: () => showSnack(
            context,
            regs == null || regs.isEmpty
                ? context.tr('Belum ada tiket event terdaftar.')
                : context.tr('Kamu terdaftar di {count} event.', {
                    'count': regs.length,
                  }),
          ),
        ),
        _StatBarItem(
          value: photoCount,
          label: 'Foto Saya',
          accent: AppColors.primary,
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => MyPhotosScreen(user: user)),
            );
            _loadPurchasedCount();
          },
        ),
        _StatBarItem(
          value: latestBib,
          label: 'BIB Aktif',
          onTap: () {
            if (latestBib == '—') {
              showSnack(
                context,
                context.tr('Daftar event untuk mendapatkan nomor BIB.'),
              );
            } else {
              _copyText(latestBib);
            }
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _profileUser;
    final surface = AppColors.surfaceOf(context);
    final line = AppColors.lineOf(context);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          // 1. Simple, Clean & Interactive Profile Header
          _staggered(
            0.0,
            0.45,
            _SimpleProfileHeader(
              user: user,
              avatarPressed: _avatarPressed,
              copiedEmail: _copiedEmail,
              onAvatarTapDown: () => setState(() => _avatarPressed = true),
              onAvatarTapUp: () {
                setState(() => _avatarPressed = false);
                _showMemberCard();
              },
              onAvatarTapCancel: () => setState(() => _avatarPressed = false),
              onCopyEmail: () => _copyText(user.email, isEmail: true),
              onOpenQr: _showMemberCard,
              onChangePhoto: _changeProfilePhoto,
              onEditName: _editName,
            ),
          ),

          const SizedBox(height: 16),

          // 2. Unified Stats Bar
          _staggered(0.12, 0.60, _buildUnifiedStatsBar(user)),

          const SizedBox(height: 16),

          // 3. Clean Interactive Settings Card
          _staggered(
            0.34,
            0.88,
            Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: line),
                boxShadow: AppColors.isDark(context)
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
              ),
              child: Column(
                children: [
                  ValueListenableBuilder<Locale>(
                    valueListenable: AppLocaleController.instance,
                    builder: (context, locale, _) => _LanguageSettingsTile(
                      locale: locale,
                      onChanged: (selectedLocale) async {
                        if (selectedLocale == null) return;
                        HapticFeedback.selectionClick();
                        try {
                          await AppLocaleController.instance.setLocale(
                            selectedLocale,
                          );
                        } catch (error) {
                          if (!context.mounted) return;
                          showSnack(
                            context,
                            context.tr('Bahasa gagal disimpan: {error}', {
                              'error': error,
                            }),
                            error: true,
                          );
                        }
                      },
                    ),
                  ),
                  Divider(height: 1, indent: 56, endIndent: 16, color: line),
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: ThemeController.instance,
                    builder: (_, mode, __) => _InteractiveToggleTile(
                      icon: mode == ThemeMode.dark
                          ? Icons.dark_mode_rounded
                          : Icons.light_mode_outlined,
                      title: 'Mode Gelap',
                      value: mode == ThemeMode.dark,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        ThemeController.instance.setDark(v);
                      },
                    ),
                  ),
                  Divider(height: 1, indent: 56, endIndent: 16, color: line),
                  _InteractiveToggleTile(
                    icon: Icons.notifications_none_rounded,
                    title: 'Notifikasi Event',
                    value: _notifyEvent,
                    onChanged: (v) async {
                      HapticFeedback.selectionClick();
                      setState(() => _notifyEvent = v);
                      try {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool(_prefNotify, v);
                      } catch (_) {}
                      if (context.mounted) {
                        showSnack(
                          context,
                          v
                              ? 'Notifikasi event diaktifkan'
                              : 'Notifikasi dimatikan',
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // 5. Understated Elegant Logout Button
          _staggered(0.46, 1.0, _SimpleLogoutButton(onTap: _logout)),
        ],
      ),
    );
  }
}

class _EditProfileNameDialog extends StatefulWidget {
  final String initialName;

  const _EditProfileNameDialog({required this.initialName});

  @override
  State<_EditProfileNameDialog> createState() => _EditProfileNameDialogState();
}

class _EditProfileNameDialogState extends State<_EditProfileNameDialog> {
  late final TextEditingController _controller;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr('Edit nama')),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          maxLength: 60,
          decoration: InputDecoration(
            labelText: context.tr('Nama lengkap'),
            border: const OutlineInputBorder(),
          ),
          validator: (value) {
            final trimmed = value?.trim() ?? '';
            if (trimmed.isEmpty) return context.tr('Nama wajib diisi');
            if (trimmed.length < 3) {
              return context.tr('Nama minimal 3 karakter');
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('Batal')),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, _controller.text.trim());
            }
          },
          child: Text(context.tr('Simpan')),
        ),
      ],
    );
  }
}

class _SimpleProfileHeader extends StatelessWidget {
  final SessionUser user;
  final bool avatarPressed;
  final bool copiedEmail;
  final VoidCallback onAvatarTapDown;
  final VoidCallback onAvatarTapUp;
  final VoidCallback onAvatarTapCancel;
  final VoidCallback onCopyEmail;
  final VoidCallback onOpenQr;
  final VoidCallback onChangePhoto;
  final VoidCallback onEditName;

  const _SimpleProfileHeader({
    required this.user,
    required this.avatarPressed,
    required this.copiedEmail,
    required this.onAvatarTapDown,
    required this.onAvatarTapUp,
    required this.onAvatarTapCancel,
    required this.onCopyEmail,
    required this.onOpenQr,
    required this.onChangePhoto,
    required this.onEditName,
  });

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.surfaceOf(context);
    final ink = AppColors.inkOf(context);
    final line = AppColors.lineOf(context);
    final muted = AppColors.mutedOf(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: line),
        boxShadow: AppColors.isDark(context)
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              GestureDetector(
                onTapDown: (_) => onAvatarTapDown(),
                onTapUp: (_) => onAvatarTapUp(),
                onTapCancel: onAvatarTapCancel,
                child: AnimatedScale(
                  scale: avatarPressed ? 0.90 : 1.0,
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutBack,
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFF8A5B), AppColors.primary],
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 30,
                      backgroundColor: surface,
                      child: ClipOval(
                        child: user.profileImagePath == null
                            ? CircleAvatar(
                                radius: 27.5,
                                backgroundColor: AppColors.isDark(context)
                                    ? AppColors.primary
                                    : AppColors.ink,
                                child: Text(
                                  user.initials,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                              )
                            : NetImage(
                                user.profileImagePath!,
                                width: 55,
                                height: 55,
                                fit: BoxFit.cover,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -3,
                bottom: -3,
                child: Tooltip(
                  message: context.tr('Ganti foto profil'),
                  child: Material(
                    color: AppColors.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onChangePhoto,
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(
                          Icons.camera_alt_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      fit: FlexFit.loose,
                      child: Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18.5,
                          fontWeight: FontWeight.w900,
                          color: ink,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        tooltip: context.tr('Edit nama'),
                        onPressed: onEditName,
                        icon: Icon(Icons.edit_rounded, size: 16, color: muted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onCopyEmail,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Row(
                      key: ValueKey(copiedEmail),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            copiedEmail
                                ? context.tr('Email disalin!')
                                : user.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: copiedEmail ? AppColors.success : muted,
                              fontWeight: copiedEmail
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(
                          copiedEmail
                              ? Icons.check_rounded
                              : Icons.copy_rounded,
                          size: 13,
                          color: copiedEmail ? AppColors.success : muted,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6.5,
                      height: 6.5,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.success,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      user.isOrganizer
                          ? context.tr('Penyelenggara')
                          : user.isPhotographer
                          ? context.tr('Fotografer')
                          : context.tr('Pelari'),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _TactileIconButton(
            icon: Icons.qr_code_2_rounded,
            tooltip: context.tr('Kartu ID'),
            onTap: onOpenQr,
          ),
        ],
      ),
    );
  }
}

class _TactileIconButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _TactileIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  State<_TactileIconButton> createState() => _TactileIconButtonState();
}

class _TactileIconButtonState extends State<_TactileIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.90 : 1.0,
          duration: const Duration(milliseconds: 110),
          child: Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AppColors.innerSurfaceOf(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.lineOf(context)),
            ),
            child: Icon(widget.icon, color: AppColors.inkOf(context), size: 22),
          ),
        ),
      ),
    );
  }
}

class _StatBarItem {
  final String value;
  final String label;
  final Color? accent;
  final VoidCallback onTap;

  const _StatBarItem({
    required this.value,
    required this.label,
    this.accent,
    required this.onTap,
  });
}

class _UnifiedStatsBar extends StatelessWidget {
  final List<_StatBarItem> items;
  const _UnifiedStatsBar({required this.items});

  @override
  Widget build(BuildContext context) {
    final line = AppColors.lineOf(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: line),
        boxShadow: AppColors.isDark(context)
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0)
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: 14,
                  endIndent: 14,
                  color: line,
                ),
              Expanded(child: _StatSlot(item: items[i])),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatSlot extends StatefulWidget {
  final _StatBarItem item;
  const _StatSlot({required this.item});

  @override
  State<_StatSlot> createState() => _StatSlotState();
}

class _StatSlotState extends State<_StatSlot> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        HapticFeedback.selectionClick();
        widget.item.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 110),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.item.value,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                    color: widget.item.accent ?? AppColors.inkOf(context),
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                context.tr(widget.item.label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.mutedOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InteractiveToggleTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _InteractiveToggleTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOf(context);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.innerSurfaceOf(context),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: ink, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                context.tr(title),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
            ),
            Switch.adaptive(
              value: value,
              activeTrackColor: AppColors.primary,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageSettingsTile extends StatelessWidget {
  final Locale locale;
  final ValueChanged<Locale?> onChanged;

  const _LanguageSettingsTile({required this.locale, required this.onChanged});

  Widget _option(BuildContext context, String languageCode) {
    final selected = locale.languageCode == languageCode;
    final label = languageCode.toUpperCase();
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: languageCode == 'id' ? 'Indonesia' : 'English',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: selected ? null : () => onChanged(Locale(languageCode)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.mutedOf(context),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOf(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.innerSurfaceOf(context),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(Icons.translate_rounded, color: ink, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.tr('Bahasa'),
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
          SizedBox(
            width: 120,
            height: 48,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Container(
                width: 104,
                height: 36,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: AppColors.innerSurfaceOf(context),
                  border: Border.all(color: AppColors.lineOf(context)),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [_option(context, 'id'), _option(context, 'en')],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SimpleLogoutButton extends StatefulWidget {
  final VoidCallback onTap;
  const _SimpleLogoutButton({required this.onTap});

  @override
  State<_SimpleLogoutButton> createState() => _SimpleLogoutButtonState();
}

class _SimpleLogoutButtonState extends State<_SimpleLogoutButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final danger = AppColors.dangerOf(context);
    final isDark = AppColors.isDark(context);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 110),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: danger.withValues(alpha: isDark ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: danger.withValues(alpha: isDark ? 0.34 : 0.22),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.logout_rounded, color: danger, size: 19),
              const SizedBox(width: 8),
              Text(
                context.tr('Keluar'),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: danger,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/user_model.dart';
import '../../data/repo/auth_repository.dart';
import '../app_routes.dart';
import 'auth_cubit.dart';

class SignUpScreen extends StatelessWidget {
  const SignUpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (c) =>
          AuthCubit(c.read<AuthRepository>(), c.read<SessionRepository>()),
      child: const _SignUpView(),
    );
  }
}

class _SignUpView extends StatefulWidget {
  const _SignUpView();

  @override
  State<_SignUpView> createState() => _SignUpViewState();
}

class _SignUpViewState extends State<_SignUpView>
    with SingleTickerProviderStateMixin {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  String _role = UserRole.runner;
  bool _hide = true;
  String _passwordValue = '';

  late final AnimationController _animCtrl;
  late final Animation<double> _headerFade;
  late final Animation<double> _cardFade;
  late final Animation<Offset> _cardSlide;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..forward();

    _headerFade = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
    );
    _cardFade = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.20, 0.90, curve: Curves.easeOut),
    );
    _cardSlide = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _animCtrl,
            curve: const Interval(0.20, 1.00, curve: Curves.easeOutCubic),
          ),
        );
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) {
      HapticFeedback.lightImpact();
      return;
    }
    HapticFeedback.selectionClick();
    context.read<AuthCubit>().signUp(
      name: _name.text,
      email: _email.text,
      password: _pass.text,
      role: _role,
    );
  }

  ({double progress, String label, Color color}) _passwordStrength(String v) {
    if (v.isEmpty) return (progress: 0, label: '', color: AppColors.line);
    var score = 0;
    if (v.length >= 6) score++;
    if (v.length >= 9) score++;
    if (RegExp(r'[A-Z]').hasMatch(v) || RegExp(r'[0-9]').hasMatch(v)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(v)) score++;

    if (score <= 1) {
      return (progress: 0.33, label: 'Lemah', color: AppColors.danger);
    }
    if (score == 2) {
      return (progress: 0.66, label: 'Cukup', color: const Color(0xFFF59E0B));
    }
    return (progress: 1.0, label: 'Kuat', color: AppColors.success);
  }

  Widget _roleCard(String role, IconData icon, String title, String sub) {
    final selected = _role == role;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_role == role) return;
          HapticFeedback.selectionClick();
          setState(() => _role = role);
        },
        child: AnimatedScale(
          scale: selected ? 1.0 : 0.97,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primary.withValues(alpha: .08)
                  : AppColors.bg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.line,
                width: selected ? 2 : 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: .12),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.primary : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        icon,
                        size: 20,
                        color: selected ? Colors.white : AppColors.muted,
                      ),
                    ),
                    AnimatedScale(
                      scale: selected ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 180),
                      child: const Icon(
                        Icons.check_circle_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: selected ? AppColors.primary : AppColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strength = _passwordStrength(_passwordValue);

    return BlocConsumer<AuthCubit, AuthState>(
      listener: (context, s) {
        if (s.status == AuthStatus.success) {
          Navigator.pushNamedAndRemoveUntil(
            context,
            AppRoutes.home,
            (_) => false,
          );
        } else if (s.status == AuthStatus.failure) {
          showSnack(context, s.message ?? 'Gagal mendaftar', error: true);
        }
      },
      builder: (context, s) {
        return Scaffold(
          backgroundColor: AppColors.bg,
          body: SingleChildScrollView(
            child: Column(
              children: [
                // ── Header gradien oranye ─────────────────────────────────
                FadeTransition(
                  opacity: _headerFade,
                  child: Container(
                    width: double.infinity,
                    clipBehavior: Clip.antiAlias,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, Color(0xFFFF7E47)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(32),
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -28,
                          top: -24,
                          child: Container(
                            width: 140,
                            height: 140,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: .10),
                            ),
                          ),
                        ),
                        SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 24, 44),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                IconButton(
                                  onPressed: () => Navigator.pop(context),
                                  style: IconButton.styleFrom(
                                    backgroundColor: Colors.white.withValues(
                                      alpha: .18,
                                    ),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.arrow_back_rounded),
                                ),
                                const SizedBox(height: 14),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: Text(
                                    context.tr('Buat akun Pelari Kalcer'),
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: Text(
                                    context.tr(
                                      'Pilih peranmu. Kamu bisa ganti kapan saja di menu Profil.',
                                    ),
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13.5,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Card Form ─────────────────────────────────────────────
                Transform.translate(
                  offset: const Offset(0, -24),
                  child: FadeTransition(
                    opacity: _cardFade,
                    child: SlideTransition(
                      position: _cardSlide,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: AppColors.line),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.ink.withValues(alpha: .06),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Form(
                            key: _form,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('Daftar sebagai'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.muted,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _roleCard(
                                      UserRole.runner,
                                      Icons.directions_run_rounded,
                                      context.tr('Pelari'),
                                      context.tr('Ikut event & beli foto'),
                                    ),
                                    const SizedBox(width: 8),
                                    _roleCard(
                                      UserRole.photographer,
                                      Icons.photo_camera_outlined,
                                      context.tr('Fotografer'),
                                      context.tr('Jual foto pelari'),
                                    ),
                                    const SizedBox(width: 8),
                                    _roleCard(
                                      UserRole.organizer,
                                      Icons.event_available_rounded,
                                      context.tr('Penyelenggara'),
                                      context.tr('Buat & kelola event'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                TextFormField(
                                  controller: _name,
                                  textCapitalization: TextCapitalization.words,
                                  textInputAction: TextInputAction.next,
                                  decoration: fieldDecoration(
                                    'Nama lengkap',
                                    icon: Icons.person_outline_rounded,
                                  ),
                                  validator: (v) => (v ?? '').trim().length < 3
                                      ? context.tr('Nama minimal 3 karakter')
                                      : null,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  decoration: fieldDecoration(
                                    'Email',
                                    icon: Icons.mail_outline_rounded,
                                  ),
                                  validator: (v) =>
                                      RegExp(
                                        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                      ).hasMatch((v ?? '').trim())
                                      ? null
                                      : context.tr('Format email tidak valid'),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _pass,
                                  obscureText: _hide,
                                  textInputAction: TextInputAction.done,
                                  onChanged: (v) =>
                                      setState(() => _passwordValue = v),
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: fieldDecoration(
                                    'Kata sandi',
                                    icon: Icons.lock_outline_rounded,
                                    suffix: IconButton(
                                      onPressed: () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _hide = !_hide);
                                      },
                                      icon: AnimatedSwitcher(
                                        duration: const Duration(
                                          milliseconds: 200,
                                        ),
                                        transitionBuilder: (child, anim) =>
                                            ScaleTransition(
                                              scale: anim,
                                              child: child,
                                            ),
                                        child: Icon(
                                          _hide
                                              ? Icons.visibility_off_rounded
                                              : Icons.visibility_rounded,
                                          key: ValueKey(_hide),
                                          color: _hide
                                              ? AppColors.muted
                                              : AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  validator: (v) => (v ?? '').length < 6
                                      ? context.tr('Minimal 6 karakter')
                                      : null,
                                ),

                                // Indikator kekuatan kata sandi interaktif
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOut,
                                  child: _passwordValue.isEmpty
                                      ? const SizedBox.shrink()
                                      : Padding(
                                          padding: const EdgeInsets.only(
                                            top: 10,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                  child: Container(
                                                    height: 5,
                                                    color: AppColors.line,
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child:
                                                        AnimatedFractionallySizedBox(
                                                          duration:
                                                              const Duration(
                                                                milliseconds:
                                                                    250,
                                                              ),
                                                          curve: Curves
                                                              .easeOutCubic,
                                                          widthFactor:
                                                              strength.progress,
                                                          child: Container(
                                                            color:
                                                                strength.color,
                                                          ),
                                                        ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                context.tr(strength.label),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: strength.color,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                ),

                                const SizedBox(height: 22),
                                PrimaryButton(
                                  label: 'Daftar',
                                  loading: s.status == AuthStatus.loading,
                                  onPressed: _submit,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // ── Footer kembali ke login ───────────────────────────────
                FadeTransition(
                  opacity: _cardFade,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.line),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              context.tr('Sudah punya akun? '),
                              style: TextStyle(color: AppColors.muted),
                            ),
                            Text(
                              context.tr('Masuk'),
                              style: TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

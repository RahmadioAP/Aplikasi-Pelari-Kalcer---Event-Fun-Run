import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/repo/auth_repository.dart';
import '../app_routes.dart';
import 'auth_cubit.dart';
import 'running_track_banner.dart';
import 'sign_up_screen.dart';

class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (c) =>
          AuthCubit(c.read<AuthRepository>(), c.read<SessionRepository>()),
      child: const _SignInView(),
    );
  }
}

class _SignInView extends StatefulWidget {
  const _SignInView();

  @override
  State<_SignInView> createState() => _SignInViewState();
}

class _SignInViewState extends State<_SignInView>
    with SingleTickerProviderStateMixin {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _remember = false;
  bool _hide = true;
  bool _formReady = false;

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

    _email.addListener(_syncFormReady);
    _pass.addListener(_syncFormReady);

    context.read<SessionRepository>().rememberedCredentials().then((c) {
      if (c != null && mounted) {
        setState(() {
          _email.text = c['email']!;
          _pass.text = c['password']!;
          _remember = true;
        });
      }
    });
  }

  void _syncFormReady() {
    final ready =
        _email.text.trim().isNotEmpty && _pass.text.trim().isNotEmpty;
    if (ready != _formReady && mounted) {
      setState(() => _formReady = ready);
    }
  }

  @override
  void dispose() {
    _email.removeListener(_syncFormReady);
    _pass.removeListener(_syncFormReady);
    _animCtrl.dispose();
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
    context.read<AuthCubit>().signIn(_email.text, _pass.text, _remember);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthCubit, AuthState>(
      listener: (context, s) {
        if (s.status == AuthStatus.success) {
          Navigator.pushNamedAndRemoveUntil(
            context,
            AppRoutes.home,
            (_) => false,
          );
        } else if (s.status == AuthStatus.failure) {
          showSnack(context, s.message ?? 'Gagal masuk', error: true);
        }
      },
      builder: (context, s) {
        return Scaffold(
          backgroundColor: AppColors.bg,
          body: SingleChildScrollView(
            child: Column(
              children: [
                // ── Header gradien oranye dengan animasi lari menonjol ───
                FadeTransition(
                  opacity: _headerFade,
                  child: RunningLoginHeader(
                    isSprinting: s.status == AuthStatus.loading,
                    formReady: _formReady,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const PelariKalcerLogo(size: 36, light: true),
                          const SizedBox(height: 14),
                          Text(
                            context.tr('Selamat datang!'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.tr(
                              'Masuk untuk ikut event lari dan temukan fotomu.',
                            ),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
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
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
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
                                TextFormField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  decoration: fieldDecoration(
                                    'Email',
                                    icon: Icons.mail_outline_rounded,
                                  ),
                                  validator: (v) {
                                    final t = (v ?? '').trim();
                                    if (t.isEmpty) {
                                      return context.tr('Email wajib diisi');
                                    }
                                    if (!RegExp(
                                      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                    ).hasMatch(t)) {
                                      return context.tr(
                                        'Format email tidak valid',
                                      );
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: _pass,
                                  obscureText: _hide,
                                  textInputAction: TextInputAction.done,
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
                                  validator: (v) => (v ?? '').isEmpty
                                      ? context.tr('Kata sandi wajib diisi')
                                      : null,
                                ),
                                const SizedBox(height: 18),
                                PrimaryButton(
                                  label: 'Masuk',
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

                // ── Footer ajakan daftar ──────────────────────────────────
                FadeTransition(
                  opacity: _cardFade,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SignUpScreen(),
                          ),
                        );
                      },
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
                              context.tr('Belum punya akun? '),
                              style: TextStyle(color: AppColors.muted),
                            ),
                            Text(
                              context.tr('Daftar sekarang'),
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

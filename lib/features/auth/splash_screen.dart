import 'dart:async';

import 'package:flutter/material.dart'
    show CircularProgressIndicator, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../core/auth/hazy_auth.dart';
import '../../core/localization/app_strings.dart';
import '../share_intake/share_intake_listener.dart';

/// Branded splash screen shown during app startup while auth initializes.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _timeout = Duration(seconds: 6);

  late final AnimationController _animController;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  Timer? _timer;
  bool _timedOut = false;
  bool _isRetrying = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _fade = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutBack),
    );
    _animController.forward();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    _armTimer();
    if (!HazyAuthBridge.isInitialized) {
      await HazyAuthBridge.initialize();
    }
    if (!mounted) return;
    _timer?.cancel();
    if (HazyAuthBridge.isInitialized) {
      if (HazyAuthBridge.isSignedIn) {
        final pendingPayload = ShareIntakeListener.takePendingPayload();
        if (pendingPayload != null) {
          // Jump straight to share confirmation on cold-start shares.
          context.go('/share-confirm', extra: pendingPayload);
        } else {
          context.go('/library');
        }
      } else {
        context.go('/sign-in');
      }
    }
  }

  void _armTimer() {
    _timer?.cancel();
    if (mounted) setState(() => _timedOut = false);
    _timer = Timer(_timeout, () {
      if (mounted && !HazyAuthBridge.isInitialized) {
        setState(() => _timedOut = true);
      }
    });
  }

  Future<void> _retry() async {
    setState(() => _isRetrying = true);
    await HazyAuthBridge.initialize();
    if (!mounted) return;
    setState(() => _isRetrying = false);
    if (HazyAuthBridge.isInitialized) {
      context.go(HazyAuthBridge.isSignedIn ? '/library' : '/sign-in');
      return;
    }
    _armTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0A0021) : theme.colorScheme.background;
    final fgColor = isDark ? const Color(0xFFF4F4F5) : theme.colorScheme.foreground;
    final mutedColor = isDark ? const Color(0xFFA1A1AA) : theme.colorScheme.mutedForeground;

    if (_timedOut) {
      final s = AppStrings.of(context);
      return Scaffold(
        backgroundColor: bgColor,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.wifiOff, size: 40, color: mutedColor),
                const SizedBox(height: 16),
                Text(
                  s.connectionTroubleTitle,
                  style: theme.textTheme.h4.copyWith(color: fgColor),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  s.connectionTroubleSubtitle,
                  style: theme.textTheme.muted.copyWith(color: mutedColor),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ShadButton(
                  onPressed: _isRetrying ? null : _retry,
                  leading: _isRetrying
                      ? const SizedBox(width: 14, height: 14)
                      : const Icon(LucideIcons.refreshCw),
                  child: Text(s.retry),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bgColor,
      body: Center(
        child: FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/icon/hazy_foreground.png',
                  width: 108,
                  height: 108,
                ),
                const SizedBox(height: 12),
                Text(
                  'Hazy',
                  style: theme.textTheme.h2.copyWith(
                    color: fgColor,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: const Color(0xFF8B6EFF),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'dart:async';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../services/storage_service.dart';

class LogoScreen extends StatefulWidget {
  const LogoScreen({super.key});

  @override
  State<LogoScreen> createState() => _LogoScreenState();
}

class _LogoScreenState extends State<LogoScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeIn;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeIn = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );
    _scaleAnim = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
    _controller.forward();

    Timer(const Duration(milliseconds: 1200), () async {
      if (!mounted) return;
      final isLoggedIn = await StorageService.isLoggedIn();
      if (!mounted) return;

      if (isLoggedIn) {
        final auth = context.read<AuthProvider>();
        await auth.checkLoginStatus();
        if (!mounted) return;

        if (auth.isLoggedIn && auth.profileComplete) {
          Navigator.of(context).pushReplacementNamed(AppRoutes.home);
        } else if (auth.isLoggedIn && auth.isVerified) {
          Navigator.of(context).pushReplacementNamed(AppRoutes.profileSetup);
        } else {
          Navigator.of(context).pushReplacementNamed(AppRoutes.splash);
        }
      } else {
        Navigator.of(context).pushReplacementNamed(AppRoutes.splash);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ✅ Thori si light green shade background
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFEAF7EF), // top — bilkul halka green
                  Color(0xFFF5FBF7), // bottom — almost white
                ],
              ),
            ),
          ),
          Center(
            child: FadeTransition(
              opacity: _fadeIn,
              child: ScaleTransition(
                scale: _scaleAnim,
                // ✅ Logo — size 150, koi text nahi
                child: Image.asset(
                  'assets/icons/app_icon.png',
                  width: 150,
                  height: 150,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── SPLASH SCREEN ────────────────────────────────────────────
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _progressController;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );
    _progressController.addListener(() {
      setState(() => _progress = _progressController.value);
    });
    _progressController.addStatusListener((status) {
      if (status == AnimationStatus.completed) _navigate();
    });
    _progressController.forward();
  }

  void _navigate() {
    if (mounted) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.onboarding);
    }
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ✅ Splash background image
          Image.asset(
            'assets/images/splash_bg.jpg',
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),

          // ✅ Green mirror overlay
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF1A6B3C).withOpacity(0.35),
                  const Color(0xFF0D4023).withOpacity(0.82),
                ],
              ),
            ),
          ),

          // ✅ Top shimmer
          Positioned(
            top: 0, left: 0, right: 0,
            height: size.height * 0.3,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withOpacity(0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // ✅ Center — logo + text
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // ✅ Logo size 150
                Image.asset(
                  'assets/icons/app_icon.png',
                  width: 150,
                  height: 150,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 20),
                const Text(
                  'Robina Matrimonial',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.white,
                    letterSpacing: 0.4,
                    shadows: [
                      Shadow(color: Colors.black38, blurRadius: 8),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Find Your Perfect Match',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),

          // ✅ Bottom progress bar
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 28,
            left: 36, right: 36,
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _progress,
                    backgroundColor: Colors.white.withOpacity(0.2),
                    valueColor:
                    const AlwaysStoppedAnimation(AppColors.white),
                    minHeight: 3,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  AppConstants.appVersion,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: Colors.white54,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
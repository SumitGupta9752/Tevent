import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../splash/presentation/screens/splash_screen.dart';
import 'intro_slider_screen.dart';

class AppLaunchGateScreen extends StatefulWidget {
  const AppLaunchGateScreen({super.key});

  @override
  State<AppLaunchGateScreen> createState() => _AppLaunchGateScreenState();
}

class _AppLaunchGateScreenState extends State<AppLaunchGateScreen> {
  bool? _showIntro;

  @override
  void initState() {
    super.initState();
    _loadLaunchState();
  }

  Future<void> _loadLaunchState() async {
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool(AppConstants.firstLaunchIntroSeenKey) ?? false;
    if (!mounted) return;
    setState(() => _showIntro = !seen);
  }

  Future<void> _completeIntro() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.firstLaunchIntroSeenKey, true);
    if (!mounted) return;
    setState(() => _showIntro = false);
  }

  @override
  Widget build(BuildContext context) {
    final showIntro = _showIntro;
    if (showIntro == null) {
      return const SplashScreen();
    }

    if (showIntro) {
      return IntroSliderScreen(onFinish: _completeIntro);
    }

    return const SplashScreen();
  }
}

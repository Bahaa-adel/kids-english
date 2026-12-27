import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../app/widgets/mascot_avatar.dart';
import '../../core/content/content_providers.dart';
import '../../core/speech/speech_providers.dart';
import '../../core/storage/profile_repository.dart';
import '../../core/storage/settings_repository.dart';

/// Initial splash screen that initializes speech once and checks English voice
/// availability before entering the app.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _runStartupChecks();
    });
  }

  Future<void> _warmUpContent() async {
    try {
      await Future.wait([
        ref.read(unitsCatalogProvider.future),
        ref.read(lettersCatalogProvider.future),
      ]);
    } catch (_) {
      // Handled by destination screens if loading fails.
    }
  }

  Future<void> _runStartupChecks() async {
    final speech = ref.read(speechServiceProvider);
    final voiceFuture = speech.initialize();
    final profileFuture = ref.read(profileProvider.future);
    final settingsFuture = ref.read(settingsProvider.future);
    await Future.wait([
      voiceFuture,
      profileFuture,
      settingsFuture,
      _warmUpContent(),
    ]);
    final voiceCheck = await voiceFuture;
    final profile = await profileFuture;

    if (!mounted) return;
    if (!voiceCheck.isReady) {
      context.go('/voice-help', extra: voiceCheck.status);
    } else if (!profile.onboardingCompleted) {
      context.go('/onboarding');
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const MascotAvatar(size: 140),
                const SizedBox(height: 24),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    AppConstants.appName,
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: AppConstants.primaryTeal,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(strokeWidth: 4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

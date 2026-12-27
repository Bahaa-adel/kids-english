import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/speech/speech_providers.dart';
import '../core/storage/settings_repository.dart';
import 'constants.dart';
import 'router.dart';
import 'theme.dart';

/// Root widget for Kids English.
/// Configures Arabic (RTL) UI, stops active speech when backgrounded,
/// and shows a gentle rest reminder when configured by parents.
class KidsEnglishApp extends ConsumerStatefulWidget {
  const KidsEnglishApp({super.key});

  @override
  ConsumerState<KidsEnglishApp> createState() => _KidsEnglishAppState();
}

class _KidsEnglishAppState extends ConsumerState<KidsEnglishApp> {
  late final AppLifecycleListener _lifecycleListener;
  Timer? _reminderTimer;
  int _activeReminderMinutes = 0;
  bool _showRestBanner = false;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onInactive: _stopSpeech,
      onPause: _stopSpeech,
      onHide: _stopSpeech,
    );
  }

  void _stopSpeech() {
    ref.read(speechServiceProvider).stop();
  }

  void _syncReminderTimer(int minutes) {
    if (_activeReminderMinutes == minutes) return;
    _activeReminderMinutes = minutes;
    _reminderTimer?.cancel();
    _reminderTimer = null;
    if (minutes > 0) {
      _reminderTimer = Timer(Duration(minutes: minutes), () {
        if (!mounted) return;
        setState(() => _showRestBanner = true);
      });
    }
  }

  @override
  void dispose() {
    _reminderTimer?.cancel();
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final reminderMinutes =
        ref.watch(settingsProvider).asData?.value.dailyReminderMinutes ?? 0;
    _syncReminderTimer(reminderMinutes);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [
        Locale('ar'),
        Locale('en'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
      builder: (context, child) {
        if (!_showRestBanner || child == null) {
          return child ?? const SizedBox.shrink();
        }
        return Stack(
          children: [
            child,
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: SafeArea(
                child: Material(
                  color: AppConstants.primaryTeal,
                  borderRadius: BorderRadius.circular(24),
                  elevation: 6,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.bedtime_rounded,
                          color: AppConstants.accentAmber,
                          size: 32,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'أحسنت اليوم! حان وقت استراحة قصيرة للعينين.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() => _showRestBanner = false);
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('حسناً'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

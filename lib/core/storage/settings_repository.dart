import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/constants.dart';
import '../speech/sfx_service.dart';
import '../speech/speech_providers.dart';

enum SpeechSpeedPreset {
  slow,
  normal,
  fast,
}

/// Parent-configurable app settings stored locally on device.
@immutable
class AppSettings {
  const AppSettings({
    this.version = 1,
    this.soundEnabled = true,
    this.speechSpeed = SpeechSpeedPreset.normal,
    this.unlockAllUnits = false,
    this.dailyReminderMinutes = 0,
  });

  final int version;
  final bool soundEnabled;
  final SpeechSpeedPreset speechSpeed;
  final bool unlockAllUnits;
  final int dailyReminderMinutes; // 0 = off, else 10/15/20/30

  AppSettings copyWith({
    bool? soundEnabled,
    SpeechSpeedPreset? speechSpeed,
    bool? unlockAllUnits,
    int? dailyReminderMinutes,
  }) {
    return AppSettings(
      version: version,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      speechSpeed: speechSpeed ?? this.speechSpeed,
      unlockAllUnits: unlockAllUnits ?? this.unlockAllUnits,
      dailyReminderMinutes: dailyReminderMinutes ?? this.dailyReminderMinutes,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'soundEnabled': soundEnabled,
        'speechSpeed': speechSpeed.name,
        'unlockAllUnits': unlockAllUnits,
        'dailyReminderMinutes': dailyReminderMinutes,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final speedName = (json['speechSpeed'] as String? ?? 'normal').trim();
    final speed = SpeechSpeedPreset.values.firstWhere(
      (e) => e.name == speedName,
      orElse: () => SpeechSpeedPreset.normal,
    );
    return AppSettings(
      version: json['version'] is int ? json['version'] as int : 1,
      soundEnabled: json['soundEnabled'] != false,
      speechSpeed: speed,
      unlockAllUnits: json['unlockAllUnits'] == true,
      dailyReminderMinutes: json['dailyReminderMinutes'] is int
          ? json['dailyReminderMinutes'] as int
          : 0,
    );
  }
}

class SettingsRepository {
  static const String storageKey = 'kids_english_settings_v1';

  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded);
      }
    } catch (_) {}
    return const AppSettings();
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(settings.toJson()));
  }
}

class SettingsNotifier extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() async {
    final loaded = await ref.read(settingsRepositoryProvider).load();
    _applyToAudio(loaded);
    return loaded;
  }

  void _applyToAudio(AppSettings settings) {
    final speech = ref.read(speechServiceProvider);
    final sfx = ref.read(sfxServiceProvider);

    speech.setSoundEnabled(settings.soundEnabled);
    sfx.setEnabled(settings.soundEnabled);

    final (normal, slow) = switch (settings.speechSpeed) {
      SpeechSpeedPreset.slow => kIsWeb
          ? (0.70, 0.45)
          : (0.34, 0.20),
      SpeechSpeedPreset.normal => kIsWeb
          ? (AppConstants.webNormalSpeechRate, AppConstants.webSlowSpeechRate)
          : (
              AppConstants.defaultNormalSpeechRate,
              AppConstants.defaultSlowSpeechRate,
            ),
      SpeechSpeedPreset.fast => kIsWeb
          ? (1.0, 0.70)
          : (0.50, 0.32),
    };
    speech.setSpeechRates(normal: normal, slow: slow);
  }

  Future<void> _update(AppSettings Function(AppSettings c) transform) async {
    final current = state.asData?.value ??
        await ref.read(settingsRepositoryProvider).load();
    final updated = transform(current);
    await ref.read(settingsRepositoryProvider).save(updated);
    _applyToAudio(updated);
    state = AsyncData(updated);
  }

  Future<void> setSoundEnabled(bool enabled) =>
      _update((c) => c.copyWith(soundEnabled: enabled));

  Future<void> setSpeechSpeed(SpeechSpeedPreset preset) =>
      _update((c) => c.copyWith(speechSpeed: preset));

  Future<void> setUnlockAllUnits(bool unlockAll) =>
      _update((c) => c.copyWith(unlockAllUnits: unlockAll));

  Future<void> setDailyReminderMinutes(int minutes) =>
      _update((c) => c.copyWith(dailyReminderMinutes: minutes));
}

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository();
});

final settingsProvider =
    AsyncNotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);


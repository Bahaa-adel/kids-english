import 'package:material_ui/material_ui.dart';

/// Central constants for the application.
/// Keeping the working name in one constant allows easy renaming.
abstract final class AppConstants {
  static const String appName = 'Kids English';
  static const String appNameAr = 'Kids English';
  static const String fontFamily = 'BalooBhaijaan2';

  /// Minimum interactive target size for children (64dp).
  static const double minChildTargetSize = 64.0;

  /// Minimum spacing between interactive controls for children (12dp).
  static const double minChildTargetSpacing = 12.0;

  /// Standard short animation duration (always under 400ms).
  static const Duration shortAnimationDuration = Duration(milliseconds: 240);

  /// Default TTS rates for Android engines (tuned slightly slow for ages 4-8).
  static const double defaultNormalSpeechRate = 0.42;
  static const double defaultSlowSpeechRate = 0.25;

  /// Default TTS rates for Web Speech API (1.0 is normal speed on browsers).
  static const double webNormalSpeechRate = 0.85;
  static const double webSlowSpeechRate = 0.55;

  static const double defaultClipSlowRate = 0.72;

  /// Asset directories.
  static const String unitsAssetPath = 'assets/content/units.json';
  static const String lettersAssetPath = 'assets/content/letters.json';
  static const String sentencesAssetPath = 'assets/content/sentences.json';
  static const String audioAssetDir = 'assets/audio';

  /// Brand palette.
  static const Color backgroundCream = Color(0xFFFFFBF2);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color primaryTeal = Color(0xFF1F9D8B);
  static const Color accentAmber = Color(0xFFFFB703);
  static const Color accentCoral = Color(0xFFFF6B57);
  static const Color textDark = Color(0xFF1E293B);
  static const Color textMuted = Color(0xFF5B6B7F);
}

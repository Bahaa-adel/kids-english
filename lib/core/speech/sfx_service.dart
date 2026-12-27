import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Plays short, gentle bundled sound effects (correct, gentle try again, celebrate).
class SfxService {
  SfxService({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;
  bool _enabled = true;

  bool get enabled => _enabled;

  void setEnabled(bool enabled) {
    _enabled = enabled;
    if (!enabled) {
      stop();
    }
  }

  Future<void> playCorrect() => _play('sfx/correct.mp3');

  Future<void> playGentleTryAgain() => _play('sfx/gentle_try_again.mp3');

  Future<void> playCelebrate() => _play('sfx/celebrate.mp3');

  Future<void> _play(String assetRelativePath) async {
    if (!_enabled) return;
    try {
      await _player.stop();
      await _player.play(AssetSource(assetRelativePath));
    } catch (_) {
      // Never block gameplay if audio playback fails in tests or muted environments.
    }
  }

  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stop();
    try {
      await _player.dispose();
    } catch (_) {}
  }
}

final sfxServiceProvider = Provider<SfxService>((ref) {
  final service = SfxService();
  ref.onDispose(service.dispose);
  return service;
});


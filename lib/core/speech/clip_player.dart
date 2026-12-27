import 'package:audioplayers/audioplayers.dart';

/// Plays pre-recorded bundled audio clips (e.g. `assets/audio/<id>.mp3`).
abstract class ClipPlayer {
  Future<void> playAsset(String assetPath, {double playbackRate = 1.0});
  Future<void> stop();
  Future<void> dispose();
}

/// Production [ClipPlayer] backed by `audioplayers`.
class AudioplayersClipPlayer implements ClipPlayer {
  AudioplayersClipPlayer({AudioPlayer? player})
      : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<void> playAsset(String assetPath, {double playbackRate = 1.0}) async {
    // audioplayers' AssetSource resolves relative to `assets/`.
    final relativePath = assetPath.startsWith('assets/')
        ? assetPath.substring('assets/'.length)
        : assetPath;
    try {
      await _player.stop();
      await _player.play(AssetSource(relativePath));
      if (playbackRate != 1.0) {
        await _player.setPlaybackRate(playbackRate);
      }
    } catch (_) {
      // iOS/iPad Safari may reject autoplay before first user gesture.
    }
  }

  @override
  Future<void> stop() async {
    await _player.stop();
  }

  @override
  Future<void> dispose() async {
    await _player.dispose();
  }
}


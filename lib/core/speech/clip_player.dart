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
    await _player.stop();
    await _player.play(AssetSource(relativePath));
    try {
      await _player.setPlaybackRate(playbackRate);
    } catch (_) {
      // Some web audio backends ignore playbackRate changes before metadata loads.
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


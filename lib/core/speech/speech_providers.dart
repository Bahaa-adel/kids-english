import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'asset_checker.dart';
import 'clip_player.dart';
import 'speech_engine.dart';
import 'speech_service.dart';

final speechServiceProvider = Provider<SpeechService>((ref) {
  final service = SpeechService(
    engine: FlutterTtsEngine(),
    clipPlayer: AudioplayersClipPlayer(),
    assetChecker: RootBundleAssetChecker(),
  );
  ref.onDispose(service.dispose);
  return service;
});


import 'package:flutter/services.dart';

/// Checks whether a bundled asset path exists in the application package.
abstract class AssetChecker {
  Future<bool> exists(String assetPath);
}

/// Checks bundled assets via Flutter's [AssetManifest].
class RootBundleAssetChecker implements AssetChecker {
  RootBundleAssetChecker({AssetBundle? bundle})
      : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  Set<String>? _cachedAssets;

  Future<Set<String>> _loadManifest() async {
    if (_cachedAssets != null) return _cachedAssets!;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
      _cachedAssets = manifest.listAssets().toSet();
    } catch (_) {
      _cachedAssets = <String>{};
    }
    return _cachedAssets!;
  }

  @override
  Future<bool> exists(String assetPath) async {
    final assets = await _loadManifest();
    return assets.contains(assetPath);
  }
}


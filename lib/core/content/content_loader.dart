import 'dart:convert';

import 'package:flutter/services.dart';

import '../../app/constants.dart';
import 'content_validator.dart';
import 'models.dart';

/// Loads lesson JSON files from the Flutter asset bundle.
class ContentLoader {
  ContentLoader({
    AssetBundle? bundle,
    ContentValidator? validator,
  })  : _bundle = bundle ?? rootBundle,
        _validator = validator ?? const ContentValidator();

  final AssetBundle _bundle;
  final ContentValidator _validator;

  Future<UnitsCatalog> loadUnits({
    String path = AppConstants.unitsAssetPath,
  }) async {
    final raw = await _bundle.loadString(path);
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('units.json root must be a JSON object.');
    }
    final catalog = UnitsCatalog.fromJson(decoded);
    final validation = _validator.validateUnits(catalog);
    if (!validation.isValid) {
      throw FormatException(
        'Invalid units.json:\n${validation.errors.join('\n')}',
      );
    }
    return catalog;
  }

  Future<LettersCatalog> loadLetters({
    String path = AppConstants.lettersAssetPath,
  }) async {
    final raw = await _bundle.loadString(path);
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('letters.json root must be a JSON object.');
    }
    final catalog = LettersCatalog.fromJson(decoded);
    final validation = _validator.validateLetters(catalog);
    if (!validation.isValid) {
      throw FormatException(
        'Invalid letters.json:\n${validation.errors.join('\n')}',
      );
    }
    return catalog;
  }

  Future<SentencesCatalog> loadSentences({
    String path = AppConstants.sentencesAssetPath,
  }) async {
    final raw = await _bundle.loadString(path);
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('sentences.json root must be a JSON object.');
    }
    final catalog = SentencesCatalog.fromJson(decoded);
    final validation = _validator.validateSentences(catalog);
    if (!validation.isValid) {
      throw FormatException(
        'Invalid sentences.json:\n${validation.errors.join('\n')}',
      );
    }
    return catalog;
  }
}


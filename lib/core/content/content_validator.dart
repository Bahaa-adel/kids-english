import 'models.dart';

/// Result of validating a [UnitsCatalog] against schema and asset rules.
class ContentValidationResult {
  const ContentValidationResult(this.errors);

  final List<String> errors;

  bool get isValid => errors.isEmpty;
}

/// Validates lesson content loaded from JSON.
class ContentValidator {
  const ContentValidator();

  /// Validates units, words, uniqueness, and optionally checks asset existence
  /// via [assetExists] (e.g., checking the bundled AssetManifest or filesystem).
  ContentValidationResult validateUnits(
    UnitsCatalog catalog, {
    bool Function(String assetPath)? assetExists,
  }) {
    final errors = <String>[];
    if (catalog.units.isEmpty) {
      errors.add('Catalog must contain at least one unit.');
      return ContentValidationResult(errors);
    }

    final seenUnitIds = <String>{};
    final seenWordIds = <String>{};

    for (final unit in catalog.units) {
      if (unit.id.isEmpty) {
        errors.add('Unit has empty id.');
      } else if (!seenUnitIds.add(unit.id)) {
        errors.add('Duplicate unit id: ${unit.id}');
      }

      if (unit.order <= 0) {
        errors.add('Unit "${unit.id}" must have a positive order.');
      }
      if (unit.titleEn.isEmpty) {
        errors.add('Unit "${unit.id}" is missing titleEn.');
      }
      if (unit.titleAr.isEmpty) {
        errors.add('Unit "${unit.id}" is missing titleAr.');
      }
      if (unit.words.isEmpty) {
        errors.add('Unit "${unit.id}" has no words.');
      }

      for (final word in unit.words) {
        if (word.id.isEmpty) {
          errors.add('Unit "${unit.id}" contains a word with empty id.');
        } else if (!seenWordIds.add(word.id)) {
          errors.add('Duplicate word id: ${word.id}');
        }

        if (word.en.isEmpty) {
          errors.add('Word "${word.id}" is missing English text (en).');
        }
        if (word.ar.isEmpty) {
          errors.add('Word "${word.id}" is missing Arabic text (ar).');
        }
        if (word.image.isEmpty) {
          errors.add('Word "${word.id}" is missing image path.');
        } else if (assetExists != null && !assetExists(word.image)) {
          errors.add('Word "${word.id}" image not found: ${word.image}');
        }
      }
    }

    return ContentValidationResult(List<String>.unmodifiable(errors));
  }

  /// Validates the 26 English letters and optionally checks asset existence.
  ContentValidationResult validateLetters(
    LettersCatalog catalog, {
    bool Function(String assetPath)? assetExists,
  }) {
    final errors = <String>[];
    if (catalog.letters.length != 26) {
      errors.add('Expected 26 letters, found ${catalog.letters.length}.');
    }

    final seen = <String>{};
    for (final item in catalog.letters) {
      if (item.upper.length != 1) {
        errors.add('Invalid letter value: "${item.letter}".');
      } else if (!seen.add(item.upper)) {
        errors.add('Duplicate letter: ${item.upper}.');
      }
      if (item.exampleWord.isEmpty) {
        errors.add('Letter "${item.upper}" is missing exampleWord.');
      }
      if (item.exampleAr.isEmpty) {
        errors.add('Letter "${item.upper}" is missing exampleAr.');
      }
      if (item.image.isEmpty) {
        errors.add('Letter "${item.upper}" is missing image path.');
      } else if (assetExists != null && !assetExists(item.image)) {
        errors.add('Letter "${item.upper}" image not found: ${item.image}');
      }
    }

    return ContentValidationResult(List<String>.unmodifiable(errors));
  }

  /// Validates all sentences and optionally checks asset existence.
  ContentValidationResult validateSentences(
    SentencesCatalog catalog, {
    bool Function(String assetPath)? assetExists,
  }) {
    final errors = <String>[];
    if (catalog.sentences.isEmpty) {
      errors.add('Sentences catalog must not be empty.');
      return ContentValidationResult(errors);
    }

    final seen = <String>{};
    for (final s in catalog.sentences) {
      if (s.id.isEmpty) {
        errors.add('Sentence has empty id.');
      } else if (!seen.add(s.id)) {
        errors.add('Duplicate sentence id: ${s.id}');
      }
      if (s.unitId.isEmpty) {
        errors.add('Sentence "${s.id}" is missing unitId.');
      }
      if (s.en.isEmpty) {
        errors.add('Sentence "${s.id}" is missing English text.');
      }
      if (s.ar.isEmpty) {
        errors.add('Sentence "${s.id}" is missing Arabic text.');
      }
      if (s.image.isEmpty) {
        errors.add('Sentence "${s.id}" is missing image path.');
      } else if (assetExists != null && !assetExists(s.image)) {
        errors.add('Sentence "${s.id}" image not found: ${s.image}');
      }
    }

    return ContentValidationResult(List<String>.unmodifiable(errors));
  }
}


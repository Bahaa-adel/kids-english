import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kids_english/core/content/content_validator.dart';
import 'package:kids_english/core/content/models.dart';

void main() {
  group('ContentValidator', () {
    const validator = ContentValidator();

    test('validates bundled assets/content/units.json (8 units, 80 words, images, and audio clips)', () {
      final file = File('assets/content/units.json');
      expect(file.existsSync(), isTrue);

      final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final catalog = UnitsCatalog.fromJson(decoded);

      final result = validator.validateUnits(
        catalog,
        assetExists: (path) => File(path).existsSync(),
      );

      expect(result.isValid, isTrue, reason: result.errors.join('\n'));
      expect(catalog.units.length, 8);
      final totalWords =
          catalog.units.fold<int>(0, (sum, u) => sum + u.words.length);
      expect(totalWords, 80);

      for (final unit in catalog.units) {
        expect(unit.words.length, 10, reason: 'Unit ${unit.id} should have 10 words');
        for (final word in unit.words) {
          final mp3 = File('assets/audio/${word.id}.mp3');
          expect(mp3.existsSync(), isTrue, reason: 'Missing ${mp3.path}');
        }
      }
    });

    test('reports duplicate word ids and missing image files', () {
      const catalog = UnitsCatalog(
        version: 1,
        units: [
          LessonUnit(
            id: 'animals',
            order: 3,
            titleEn: 'Animals',
            titleAr: 'الحيوانات',
            colorHex: '#2BB673',
            words: [
              WordItem(
                id: 'animals_cat',
                en: 'cat',
                ar: 'قطة',
                image: 'assets/images/does_not_exist.png',
              ),
              WordItem(
                id: 'animals_cat',
                en: '',
                ar: 'كلب',
                image: 'assets/images/animals_dog.png',
              ),
            ],
          ),
        ],
      );

      final result = validator.validateUnits(
        catalog,
        assetExists: (_) => false,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errors.any((e) => e.contains('Duplicate word id')),
        isTrue,
      );
      expect(
        result.errors.any((e) => e.contains('missing English text')),
        isTrue,
      );
      expect(
        result.errors.any((e) => e.contains('image not found')),
        isTrue,
      );
    });

    test('validates bundled assets/content/letters.json, images, and audio clips', () {
      final file = File('assets/content/letters.json');
      expect(file.existsSync(), isTrue);

      final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final catalog = LettersCatalog.fromJson(decoded);

      final result = validator.validateLetters(
        catalog,
        assetExists: (path) => File(path).existsSync(),
      );

      expect(result.isValid, isTrue, reason: result.errors.join('\n'));
      expect(catalog.letters.length, 26);

      for (final item in catalog.letters) {
        final mp3 = File('assets/audio/letter_${item.lower}.mp3');
        expect(mp3.existsSync(), isTrue, reason: 'Missing ${mp3.path}');
      }
    });

    test('validates bundled assets/content/sentences.json (16 sentences, images, and audio clips)', () {
      final file = File('assets/content/sentences.json');
      expect(file.existsSync(), isTrue);

      final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final catalog = SentencesCatalog.fromJson(decoded);

      final result = validator.validateSentences(
        catalog,
        assetExists: (path) => File(path).existsSync(),
      );

      expect(result.isValid, isTrue, reason: result.errors.join('\n'));
      expect(catalog.sentences.length, 16);

      for (final s in catalog.sentences) {
        final mp3 = File('assets/audio/${s.id}.mp3');
        expect(mp3.existsSync(), isTrue, reason: 'Missing ${mp3.path}');
      }
    });
  });
}


import 'package:material_ui/material_ui.dart';

/// A single vocabulary word inside a [LessonUnit].
@immutable
class WordItem {
  const WordItem({
    required this.id,
    required this.en,
    required this.ar,
    required this.image,
  });

  final String id;
  final String en;
  final String ar;
  final String image;

  factory WordItem.fromJson(Map<String, dynamic> json) {
    return WordItem(
      id: (json['id'] as String? ?? '').trim(),
      en: (json['en'] as String? ?? '').trim(),
      ar: (json['ar'] as String? ?? '').trim(),
      image: (json['image'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'en': en,
        'ar': ar,
        'image': image,
      };
}

/// A themed unit of English words loaded from JSON.
@immutable
class LessonUnit {
  const LessonUnit({
    required this.id,
    required this.order,
    required this.titleEn,
    required this.titleAr,
    required this.colorHex,
    required this.words,
  });

  final String id;
  final int order;
  final String titleEn;
  final String titleAr;
  final String colorHex;
  final List<WordItem> words;

  Color get color => _parseHexColor(colorHex);

  factory LessonUnit.fromJson(Map<String, dynamic> json) {
    final rawWords = json['words'] as List<dynamic>? ?? const [];
    return LessonUnit(
      id: (json['id'] as String? ?? '').trim(),
      order: json['order'] is int ? json['order'] as int : 0,
      titleEn: (json['titleEn'] as String? ?? '').trim(),
      titleAr: (json['titleAr'] as String? ?? '').trim(),
      colorHex: (json['color'] as String? ?? '#2BB673').trim(),
      words: rawWords
          .whereType<Map<String, dynamic>>()
          .map(WordItem.fromJson)
          .toList(growable: false),
    );
  }

  static Color _parseHexColor(String hex) {
    final cleaned = hex.replaceFirst('#', '').trim();
    if (cleaned.length == 6) {
      final value = int.tryParse('FF$cleaned', radix: 16);
      if (value != null) return Color(value);
    } else if (cleaned.length == 8) {
      final value = int.tryParse(cleaned, radix: 16);
      if (value != null) return Color(value);
    }
    return const Color(0xFF2BB673);
  }
}

/// Top-level container parsed from `assets/content/units.json`.
@immutable
class UnitsCatalog {
  const UnitsCatalog({
    required this.version,
    required this.units,
  });

  final int version;
  final List<LessonUnit> units;

  LessonUnit? findById(String id) {
    for (final unit in units) {
      if (unit.id == id) return unit;
    }
    return null;
  }

  factory UnitsCatalog.fromJson(Map<String, dynamic> json) {
    final rawUnits = json['units'] as List<dynamic>? ?? const [];
    final units = rawUnits
        .whereType<Map<String, dynamic>>()
        .map(LessonUnit.fromJson)
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    return UnitsCatalog(
      version: json['version'] is int ? json['version'] as int : 1,
      units: List<LessonUnit>.unmodifiable(units),
    );
  }
}

/// A single English alphabet letter and its example word.
@immutable
class LetterItem {
  const LetterItem({
    required this.letter,
    required this.exampleWord,
    required this.exampleAr,
    required this.image,
    required this.colorHex,
    this.noteAr,
  });

  final String letter;
  final String exampleWord;
  final String exampleAr;
  final String image;
  final String colorHex;
  final String? noteAr;

  String get upper => letter.toUpperCase();
  String get lower => letter.toLowerCase();
  Color get color => LessonUnit._parseHexColor(colorHex);

  factory LetterItem.fromJson(Map<String, dynamic> json) {
    return LetterItem(
      letter: (json['letter'] as String? ?? '').trim().toUpperCase(),
      exampleWord: (json['exampleWord'] as String? ?? '').trim(),
      exampleAr: (json['exampleAr'] as String? ?? '').trim(),
      image: (json['image'] as String? ?? '').trim(),
      colorHex: (json['color'] as String? ?? '#1F9D8B').trim(),
      noteAr: (json['noteAr'] as String?)?.trim(),
    );
  }
}

/// Top-level container parsed from `assets/content/letters.json`.
@immutable
class LettersCatalog {
  const LettersCatalog({
    required this.version,
    required this.letters,
  });

  final int version;
  final List<LetterItem> letters;

  int indexOfLetter(String letter) {
    final target = letter.trim().toUpperCase();
    return letters.indexWhere((item) => item.upper == target);
  }

  factory LettersCatalog.fromJson(Map<String, dynamic> json) {
    final rawLetters = json['letters'] as List<dynamic>? ?? const [];
    final letters = rawLetters
        .whereType<Map<String, dynamic>>()
        .map(LetterItem.fromJson)
        .toList(growable: false);
    return LettersCatalog(
      version: json['version'] is int ? json['version'] as int : 1,
      letters: List<LetterItem>.unmodifiable(letters),
    );
  }
}

/// A short English sentence tied to a [LessonUnit].
@immutable
class SentenceItem {
  const SentenceItem({
    required this.id,
    required this.unitId,
    required this.en,
    required this.ar,
    required this.image,
  });

  final String id;
  final String unitId;
  final String en;
  final String ar;
  final String image;

  factory SentenceItem.fromJson(Map<String, dynamic> json) {
    return SentenceItem(
      id: (json['id'] as String? ?? '').trim(),
      unitId: (json['unitId'] as String? ?? '').trim(),
      en: (json['en'] as String? ?? '').trim(),
      ar: (json['ar'] as String? ?? '').trim(),
      image: (json['image'] as String? ?? '').trim(),
    );
  }
}

/// Top-level container parsed from `assets/content/sentences.json`.
@immutable
class SentencesCatalog {
  const SentencesCatalog({
    required this.version,
    required this.sentences,
  });

  final int version;
  final List<SentenceItem> sentences;

  List<SentenceItem> forUnit(String unitId) {
    return sentences.where((s) => s.unitId == unitId).toList(growable: false);
  }

  factory SentencesCatalog.fromJson(Map<String, dynamic> json) {
    final raw = json['sentences'] as List<dynamic>? ?? const [];
    final items = raw
        .whereType<Map<String, dynamic>>()
        .map(SentenceItem.fromJson)
        .toList(growable: false);
    return SentencesCatalog(
      version: json['version'] is int ? json['version'] as int : 1,
      sentences: List<SentenceItem>.unmodifiable(items),
    );
  }
}

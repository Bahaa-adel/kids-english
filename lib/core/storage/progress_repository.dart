import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../content/models.dart';

/// Star calculation rule from PLAN.md:
/// - 3 stars for 7 to 8 correct on the first try
/// - 2 stars for 5 to 6 correct on the first try
/// - 1 star otherwise (finishing always earns at least 1 star)
int calculateQuizStars(int firstTryCorrect) {
  if (firstTryCorrect >= 7) return 3;
  if (firstTryCorrect >= 5) return 2;
  return 1;
}

/// Progress for a single lesson unit.
@immutable
class UnitProgress {
  const UnitProgress({
    this.learnDone = false,
    this.listenDone = false,
    this.matchDone = false,
    this.quizDone = false,
    this.bestStars = 0,
    this.stickerEarned = false,
  });

  final bool learnDone;
  final bool listenDone;
  final bool matchDone;
  final bool quizDone;
  final int bestStars;
  final bool stickerEarned;

  UnitProgress copyWith({
    bool? learnDone,
    bool? listenDone,
    bool? matchDone,
    bool? quizDone,
    int? bestStars,
    bool? stickerEarned,
  }) {
    return UnitProgress(
      learnDone: learnDone ?? this.learnDone,
      listenDone: listenDone ?? this.listenDone,
      matchDone: matchDone ?? this.matchDone,
      quizDone: quizDone ?? this.quizDone,
      bestStars: bestStars ?? this.bestStars,
      stickerEarned: stickerEarned ?? this.stickerEarned,
    );
  }

  Map<String, dynamic> toJson() => {
        'learnDone': learnDone,
        'listenDone': listenDone,
        'matchDone': matchDone,
        'quizDone': quizDone,
        'bestStars': bestStars,
        'stickerEarned': stickerEarned,
      };

  factory UnitProgress.fromJson(Map<String, dynamic> json) {
    return UnitProgress(
      learnDone: json['learnDone'] == true,
      listenDone: json['listenDone'] == true,
      matchDone: json['matchDone'] == true,
      quizDone: json['quizDone'] == true,
      bestStars: json['bestStars'] is int ? json['bestStars'] as int : 0,
      stickerEarned: json['stickerEarned'] == true,
    );
  }
}

/// Versioned progress snapshot stored locally in `shared_preferences`.
@immutable
class AppProgress {
  const AppProgress({
    this.version = 1,
    this.units = const {},
    this.reviewStreaks = const {},
    this.lettersBestStars = 0,
  });

  final int version;
  final Map<String, UnitProgress> units;

  /// Map of `wordId -> first-try correct streak`.
  /// A word enters this map with streak 0 when missed on the first try,
  /// and is removed once it reaches 3 first-try correct answers.
  final Map<String, int> reviewStreaks;

  final int lettersBestStars;

  Set<String> get reviewWordIds => reviewStreaks.keys.toSet();

  UnitProgress progressForUnit(String unitId) =>
      units[unitId] ?? const UnitProgress();

  /// Records a word outcome and returns an updated [AppProgress].
  /// - Miss on first try -> adds to review list with streak 0.
  /// - Correct on first try -> increments streak if in review list; removes at 3.
  AppProgress recordWordAttempt({
    required String wordId,
    required bool correctOnFirstTry,
  }) {
    final nextReview = Map<String, int>.from(reviewStreaks);
    if (!correctOnFirstTry) {
      nextReview[wordId] = 0;
    } else if (nextReview.containsKey(wordId)) {
      final nextStreak = (nextReview[wordId] ?? 0) + 1;
      if (nextStreak >= 3) {
        nextReview.remove(wordId);
      } else {
        nextReview[wordId] = nextStreak;
      }
    }
    return AppProgress(
      version: version,
      units: units,
      reviewStreaks: Map<String, int>.unmodifiable(nextReview),
      lettersBestStars: lettersBestStars,
    );
  }

  AppProgress markUnitActivityDone(String unitId, String activity) {
    final current = progressForUnit(unitId);
    final updated = switch (activity) {
      'learn' => current.copyWith(learnDone: true),
      'listen' => current.copyWith(listenDone: true),
      'match' => current.copyWith(matchDone: true),
      _ => current,
    };
    final nextUnits = Map<String, UnitProgress>.from(units)
      ..[unitId] = updated;
    return AppProgress(
      version: version,
      units: Map<String, UnitProgress>.unmodifiable(nextUnits),
      reviewStreaks: reviewStreaks,
      lettersBestStars: lettersBestStars,
    );
  }

  AppProgress recordUnitQuiz({
    required String unitId,
    required int firstTryCorrect,
  }) {
    final earnedStars = calculateQuizStars(firstTryCorrect);
    final current = progressForUnit(unitId);
    final updated = current.copyWith(
      quizDone: true,
      bestStars: max(current.bestStars, earnedStars),
      stickerEarned: true,
    );
    final nextUnits = Map<String, UnitProgress>.from(units)
      ..[unitId] = updated;
    return AppProgress(
      version: version,
      units: Map<String, UnitProgress>.unmodifiable(nextUnits),
      reviewStreaks: reviewStreaks,
      lettersBestStars: lettersBestStars,
    );
  }

  AppProgress recordLettersQuiz({required int firstTryCorrect}) {
    final earnedStars = calculateQuizStars(firstTryCorrect);
    return AppProgress(
      version: version,
      units: units,
      reviewStreaks: reviewStreaks,
      lettersBestStars: max(lettersBestStars, earnedStars),
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'units': {
          for (final entry in units.entries) entry.key: entry.value.toJson(),
        },
        'reviewStreaks': reviewStreaks,
        'lettersBestStars': lettersBestStars,
      };

  factory AppProgress.fromJson(Map<String, dynamic> json) {
    final rawUnits = json['units'] as Map<String, dynamic>? ?? const {};
    final parsedUnits = <String, UnitProgress>{};
    for (final entry in rawUnits.entries) {
      if (entry.value is Map<String, dynamic>) {
        parsedUnits[entry.key] =
            UnitProgress.fromJson(entry.value as Map<String, dynamic>);
      }
    }

    final rawReview =
        json['reviewStreaks'] as Map<String, dynamic>? ?? const {};
    final parsedReview = <String, int>{};
    for (final entry in rawReview.entries) {
      if (entry.value is int) {
        parsedReview[entry.key] = entry.value as int;
      }
    }

    return AppProgress(
      version: json['version'] is int ? json['version'] as int : 1,
      units: Map<String, UnitProgress>.unmodifiable(parsedUnits),
      reviewStreaks: Map<String, int>.unmodifiable(parsedReview),
      lettersBestStars: json['lettersBestStars'] is int
          ? json['lettersBestStars'] as int
          : 0,
    );
  }
}

/// Picks [count] words from [words], prioritizing words currently in [reviewIds]
/// so missed words appear more often in later games.
List<WordItem> selectWordsWithReviewPriority(
  List<WordItem> words,
  Set<String> reviewIds, {
  required int count,
  Random? random,
}) {
  if (words.isEmpty) return const [];
  final rng = random ?? Random();
  final reviewPool = words.where((w) => reviewIds.contains(w.id)).toList()
    ..shuffle(rng);
  final regularPool = words.where((w) => !reviewIds.contains(w.id)).toList()
    ..shuffle(rng);

  final selected = <WordItem>[];
  for (final w in reviewPool) {
    if (selected.length >= count) break;
    selected.add(w);
  }
  for (final w in regularPool) {
    if (selected.length >= count) break;
    selected.add(w);
  }
  selected.shuffle(rng);
  return selected;
}

/// Persists [AppProgress] as versioned JSON in `shared_preferences`.
class ProgressRepository {
  static const String storageKey = 'kids_english_progress_v1';

  Future<AppProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return const AppProgress();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppProgress.fromJson(decoded);
      }
    } catch (_) {}
    return const AppProgress();
  }

  Future<void> save(AppProgress progress) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(progress.toJson()));
  }

  Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }
}

class ProgressNotifier extends AsyncNotifier<AppProgress> {
  @override
  Future<AppProgress> build() {
    return ref.read(progressRepositoryProvider).load();
  }

  Future<void> _update(AppProgress Function(AppProgress current) transform) async {
    final current = state.asData?.value ?? await ref.read(progressRepositoryProvider).load();
    final updated = transform(current);
    await ref.read(progressRepositoryProvider).save(updated);
    state = AsyncData(updated);
  }

  Future<void> recordWordAttempt({
    required String wordId,
    required bool correctOnFirstTry,
  }) {
    return _update(
      (c) => c.recordWordAttempt(
        wordId: wordId,
        correctOnFirstTry: correctOnFirstTry,
      ),
    );
  }

  Future<void> markUnitActivityDone(String unitId, String activity) {
    return _update((c) => c.markUnitActivityDone(unitId, activity));
  }

  Future<void> recordUnitQuiz({
    required String unitId,
    required int firstTryCorrect,
  }) {
    return _update(
      (c) => c.recordUnitQuiz(
        unitId: unitId,
        firstTryCorrect: firstTryCorrect,
      ),
    );
  }

  Future<void> recordLettersQuiz({required int firstTryCorrect}) {
    return _update(
      (c) => c.recordLettersQuiz(firstTryCorrect: firstTryCorrect),
    );
  }

  Future<void> resetProgress() async {
    await ref.read(progressRepositoryProvider).reset();
    state = const AsyncData(AppProgress());
  }
}

final progressRepositoryProvider = Provider<ProgressRepository>((ref) {
  return ProgressRepository();
});

final progressProvider =
    AsyncNotifierProvider<ProgressNotifier, AppProgress>(ProgressNotifier.new);


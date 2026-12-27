import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kids_english/core/content/models.dart';
import 'package:kids_english/core/storage/progress_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('calculateQuizStars', () {
    test('awards 3 stars for 7-8, 2 for 5-6, and 1 otherwise', () {
      expect(calculateQuizStars(8), 3);
      expect(calculateQuizStars(7), 3);
      expect(calculateQuizStars(6), 2);
      expect(calculateQuizStars(5), 2);
      expect(calculateQuizStars(4), 1);
      expect(calculateQuizStars(0), 1);
    });
  });

  group('AppProgress review list', () {
    test('adds missed word and removes after 3 first-try correct answers', () {
      var progress = const AppProgress();

      // Miss on first try -> enters review list at streak 0.
      progress = progress.recordWordAttempt(
        wordId: 'animals_cat',
        correctOnFirstTry: false,
      );
      expect(progress.reviewWordIds, contains('animals_cat'));
      expect(progress.reviewStreaks['animals_cat'], 0);

      // 1st and 2nd first-try hits -> stays in review list.
      progress = progress.recordWordAttempt(
        wordId: 'animals_cat',
        correctOnFirstTry: true,
      );
      expect(progress.reviewStreaks['animals_cat'], 1);

      progress = progress.recordWordAttempt(
        wordId: 'animals_cat',
        correctOnFirstTry: true,
      );
      expect(progress.reviewStreaks['animals_cat'], 2);

      // 3rd first-try hit -> removed from review list.
      progress = progress.recordWordAttempt(
        wordId: 'animals_cat',
        correctOnFirstTry: true,
      );
      expect(progress.reviewWordIds, isNot(contains('animals_cat')));
    });

    test('prioritizes review words in selectWordsWithReviewPriority', () {
      final words = [
        for (var i = 0; i < 6; i++)
          WordItem(
            id: 'w_$i',
            en: 'word$i',
            ar: 'كلمة$i',
            image: 'assets/images/animals_cat.png',
          ),
      ];
      final picked = selectWordsWithReviewPriority(
        words,
        {'w_4', 'w_5'},
        count: 3,
        random: Random(42),
      );
      final ids = picked.map((w) => w.id).toSet();
      expect(ids, containsAll(['w_4', 'w_5']));
      expect(ids.length, 3);
    });
  });

  group('ProgressRepository persistence', () {
    test('saves and loads unit stars, activities, and review streaks', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = ProgressRepository();

      var progress = const AppProgress()
          .markUnitActivityDone('animals', 'learn')
          .recordUnitQuiz(unitId: 'animals', firstTryCorrect: 7)
          .recordWordAttempt(wordId: 'animals_dog', correctOnFirstTry: false)
          .recordLettersQuiz(firstTryCorrect: 6);

      await repo.save(progress);
      final loaded = await repo.load();

      expect(loaded.progressForUnit('animals').learnDone, isTrue);
      expect(loaded.progressForUnit('animals').quizDone, isTrue);
      expect(loaded.progressForUnit('animals').bestStars, 3);
      expect(loaded.progressForUnit('animals').stickerEarned, isTrue);
      expect(loaded.reviewWordIds, contains('animals_dog'));
      expect(loaded.lettersBestStars, 2);
    });
  });
}


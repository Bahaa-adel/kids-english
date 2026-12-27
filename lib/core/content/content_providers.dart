import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'content_loader.dart';
import 'models.dart';

final contentLoaderProvider = Provider<ContentLoader>((ref) {
  return ContentLoader();
});

final unitsCatalogProvider = FutureProvider<UnitsCatalog>((ref) async {
  final loader = ref.watch(contentLoaderProvider);
  return loader.loadUnits();
});

final lettersCatalogProvider = FutureProvider<LettersCatalog>((ref) async {
  final loader = ref.watch(contentLoaderProvider);
  return loader.loadLetters();
});

final sentencesCatalogProvider = FutureProvider<SentencesCatalog>((ref) async {
  final loader = ref.watch(contentLoaderProvider);
  return loader.loadSentences();
});


import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../core/content/content_providers.dart';
import '../../core/content/models.dart';
import '../../core/speech/speech_providers.dart';
import '../../core/storage/progress_repository.dart';

/// A–Z grid of English letters. Tapping a letter opens its detail and tracing screen.
class LettersGridScreen extends ConsumerWidget {
  const LettersGridScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lettersAsync = ref.watch(lettersCatalogProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 76,
        leading: Padding(
          padding: const EdgeInsets.all(6),
          child: IconButton(
            onPressed: () {
              ref.read(speechServiceProvider).stop();
              context.pop();
            },
            icon: const Icon(Icons.arrow_back_rounded, size: 32),
            tooltip: 'رجوع',
            style: IconButton.styleFrom(
              minimumSize: const Size(
                AppConstants.minChildTargetSize,
                AppConstants.minChildTargetSize,
              ),
            ),
          ),
        ),
        title: const Text('الحروف الإنجليزية'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: lettersAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(strokeWidth: 4),
              ),
              error: (_, _) => Center(
                child: Text(
                  'تعذر تحميل الحروف',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              data: (catalog) {
                final lettersStars = ref
                        .watch(progressProvider)
                        .asData
                        ?.value
                        .lettersBestStars ??
                    0;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: SizedBox(
                        width: double.infinity,
                        height: AppConstants.minChildTargetSize + 4,
                        child: FilledButton.icon(
                          key: const Key('letters_play_game_button'),
                          onPressed: () {
                            ref.read(speechServiceProvider).stop();
                            context.push('/letters/quiz');
                          },
                          icon: const Icon(
                            Icons.sports_esports_rounded,
                            size: 32,
                          ),
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('العب مع الحروف (اختر الحرف)'),
                              if (lettersStars > 0) ...[
                                const SizedBox(width: 8),
                                for (var i = 0; i < lettersStars; i++)
                                  const Icon(
                                    Icons.star_rounded,
                                    color: AppConstants.accentAmber,
                                    size: 24,
                                  ),
                              ],
                            ],
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF3B82F6),
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Directionality(
                        // Keep A–Z flowing left-to-right naturally.
                        textDirection: TextDirection.ltr,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final crossAxisCount =
                                constraints.maxWidth >= 520 ? 5 : 4;
                            return GridView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 12, 16, 24),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: crossAxisCount,
                                mainAxisSpacing:
                                    AppConstants.minChildTargetSpacing,
                                crossAxisSpacing:
                                    AppConstants.minChildTargetSpacing,
                                childAspectRatio: 0.95,
                              ),
                              itemCount: catalog.letters.length,
                              itemBuilder: (context, index) {
                                final item = catalog.letters[index];
                                return _LetterTile(
                                  item: item,
                                  onTap: () {
                                    ref.read(speechServiceProvider).stop();
                                    context.push('/letters/${item.upper}');
                                  },
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _LetterTile extends StatelessWidget {
  const _LetterTile({
    required this.item,
    required this.onTap,
  });

  final LetterItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '${item.upper}, ${item.exampleWord}',
      child: Material(
        color: item.color,
        borderRadius: BorderRadius.circular(24),
        elevation: 2,
        shadowColor: item.color.withValues(alpha: 0.35),
        child: InkWell(
          key: Key('letter_tile_${item.upper}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${item.upper} ${item.lower}',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontSize: 28,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.exampleWord,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


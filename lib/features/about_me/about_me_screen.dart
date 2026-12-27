import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../app/widgets/child_avatar.dart';
import '../../app/widgets/turtle_icon.dart';
import '../../core/speech/speech_providers.dart';
import '../../core/speech/speech_service.dart';
import '../../core/storage/profile_repository.dart';

@immutable
class _IntroCardData {
  const _IntroCardData({
    required this.id,
    required this.clipId,
    required this.en,
    required this.ar,
    required this.icon,
    required this.color,
    this.imageAsset,
    this.useAvatar = false,
    this.needsNameHint = false,
  });

  final String id;
  final String clipId;
  final String en;
  final String ar;
  final IconData icon;
  final Color color;
  final String? imageAsset;
  final bool useAvatar;
  final bool needsNameHint;
}

/// Interactive "About Me / عرّف بنفسك" lesson teaching the child how to say:
/// Hello, their name, boy/girl, their age, where they live, and Nice to meet you!
class AboutMeScreen extends ConsumerStatefulWidget {
  const AboutMeScreen({super.key});

  @override
  ConsumerState<AboutMeScreen> createState() => _AboutMeScreenState();
}

class _AboutMeScreenState extends ConsumerState<AboutMeScreen> {
  int _index = 0;
  bool _showArabic = false;
  bool _completed = false;
  bool _playingFullIntro = false;
  String? _lastAutoSpokenKey;
  SpeechService? _speechService;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speechService = ref.read(speechServiceProvider);
  }

  @override
  void dispose() {
    _playingFullIntro = false;
    _speechService?.stop();
    super.dispose();
  }

  Future<void> _playFullIntroduction(List<_IntroCardData> cards) async {
    if (_playingFullIntro) {
      setState(() => _playingFullIntro = false);
      await ref.read(speechServiceProvider).stop();
      return;
    }
    setState(() {
      _playingFullIntro = true;
      _completed = false;
      _showArabic = false;
    });
    for (var i = 0; i < cards.length; i++) {
      if (!mounted || !_playingFullIntro) break;
      final card = cards[i];
      setState(() {
        _index = i;
        _showArabic = false;
      });
      _lastAutoSpokenKey = '${card.id}:${card.en}';
      _speakCard(card);
      await Future<void>.delayed(const Duration(milliseconds: 2200));
    }
    if (mounted) {
      setState(() => _playingFullIntro = false);
    }
  }

  List<_IntroCardData> _buildCards(ChildProfile profile) {
    final spokenName = profile.spokenEnglishName;
    final hasName = spokenName.isNotEmpty;
    final displayArName = profile.nickname.isNotEmpty
        ? profile.nickname
        : (hasName ? spokenName : '...');

    final isGirl = profile.gender == 'girl';
    final ageWord = ageToEnglishWord(profile.age);
    final country = profile.country;
    final hasCity = profile.cityEn.isNotEmpty;

    final liveEn = hasCity
        ? 'I live in ${profile.cityEn}, ${country.en}.'
        : 'I live in ${country.en}.';
    final liveAr = hasCity
        ? 'أنا أسكن في ${profile.cityEn}، ${country.ar}.'
        : 'أنا أسكن في ${country.ar}.';
    // Use pre-recorded studio MP3 when no custom city is entered; fall back to
    // dynamic TTS when a custom city is specified.
    final liveClipId = hasCity ? 'intro_custom_city' : country.clipId;

    return [
      const _IntroCardData(
        id: 'hello',
        clipId: 'intro_hello',
        en: 'Hello!',
        ar: 'مرحباً!',
        icon: Icons.waving_hand_rounded,
        color: Color(0xFFF59E0B),
        useAvatar: true,
      ),
      _IntroCardData(
        id: 'name',
        clipId: hasName ? 'intro_custom_name' : 'intro_my_name_prompt',
        en: hasName ? 'My name is $spokenName.' : 'My name is ...',
        ar: 'اسمي $displayArName.',
        icon: Icons.badge_rounded,
        color: const Color(0xFF1F9D8B),
        useAvatar: true,
        needsNameHint: !hasName,
      ),
      _IntroCardData(
        id: 'gender',
        clipId: isGirl ? 'intro_girl' : 'intro_boy',
        en: isGirl ? 'I am a girl.' : 'I am a boy.',
        ar: isGirl ? 'أنا بنت.' : 'أنا ولد.',
        icon: isGirl ? Icons.girl_rounded : Icons.boy_rounded,
        color: isGirl ? const Color(0xFFEC4899) : const Color(0xFF3B82F6),
        imageAsset: isGirl ? 'assets/images/family_girl.png' : null,
      ),
      _IntroCardData(
        id: 'age',
        clipId: 'intro_age_${profile.age}',
        en: 'I am $ageWord years old.',
        ar: 'عمري ${profile.age} سنوات.',
        icon: Icons.cake_rounded,
        color: const Color(0xFF8B5CF6),
      ),
      _IntroCardData(
        id: 'live',
        clipId: liveClipId,
        en: liveEn,
        ar: liveAr,
        icon: Icons.home_rounded,
        color: const Color(0xFF10B981),
        imageAsset: 'assets/images/home_house.png',
      ),
      const _IntroCardData(
        id: 'nice',
        clipId: 'intro_nice_to_meet',
        en: 'Nice to meet you!',
        ar: 'تشرّفت بمعرفتك!',
        icon: Icons.favorite_rounded,
        color: Color(0xFFFF6B57),
        useAvatar: true,
      ),
    ];
  }

  void _speakCard(_IntroCardData card, {bool slow = false}) {
    ref.read(speechServiceProvider).speakItem(
          id: card.clipId,
          text: card.en,
          slow: slow,
        );
  }

  void _scheduleAutoSpeak(_IntroCardData card) {
    final key = '${card.id}:${card.en}';
    if (_lastAutoSpokenKey == key) return;
    _lastAutoSpokenKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _speakCard(card);
    });
  }

  void _goToIndex(int nextIndex, List<_IntroCardData> cards) {
    if (nextIndex < 0) return;
    if (nextIndex >= cards.length) {
      ref.read(speechServiceProvider).stop();
      setState(() => _completed = true);
      return;
    }
    setState(() {
      _index = nextIndex;
      _showArabic = false;
      _completed = false;
    });
    final card = cards[nextIndex];
    _lastAutoSpokenKey = '${card.id}:${card.en}';
    _speakCard(card);
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider).asData?.value ??
        const ChildProfile();
    final cards = _buildCards(profile);
    final theme = Theme.of(context);

    if (_completed) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: ChildAvatar(
                        avatar: profile.avatar,
                        size: 112,
                        selected: true,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'أحسنت!',
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: AppConstants.primaryTeal,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'أصبحت تعرف كيف تقدّم نفسك بالإنجليزية!',
                      style: theme.textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    FilledButton.icon(
                      onPressed: () {
                        setState(() {
                          _index = 0;
                          _showArabic = false;
                          _completed = false;
                          _lastAutoSpokenKey = null;
                        });
                      },
                      icon: const Icon(Icons.replay_rounded, size: 28),
                      label: const Text('أعد التعريف'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppConstants.primaryTeal,
                      ),
                    ),
                    const SizedBox(height: AppConstants.minChildTargetSpacing),
                    OutlinedButton.icon(
                      onPressed: () {
                        ref.read(speechServiceProvider).stop();
                        context.pop();
                      },
                      icon: const Icon(Icons.home_rounded, size: 28),
                      label: const Text('الصفحة الرئيسية'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(
                          AppConstants.minChildTargetSize,
                          AppConstants.minChildTargetSize,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: AppConstants.fontFamily,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final card = cards[_index];
    _scheduleAutoSpeak(card);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final animDuration = disableAnimations
        ? Duration.zero
        : AppConstants.shortAnimationDuration;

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
        title: const Text('عرّف بنفسك'),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: IconButton(
              key: const Key('about_me_edit_profile'),
              onPressed: () {
                ref.read(speechServiceProvider).stop();
                context.push('/profile');
              },
              icon: const Icon(Icons.edit_rounded, size: 28),
              tooltip: 'تعديل بياناتي',
              style: IconButton.styleFrom(
                minimumSize: const Size(56, 56),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 14),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: card.color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  '${_index + 1} من ${cards.length}',
                  style: TextStyle(
                    color: card.color,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: animDuration,
                      child: Material(
                        key: ValueKey('${card.id}:${card.en}'),
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(32),
                        elevation: 3,
                        shadowColor: card.color.withValues(alpha: 0.2),
                        child: InkWell(
                          onTap: () => _speakCard(card),
                          borderRadius: BorderRadius.circular(32),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(32),
                              border: Border.all(
                                color: card.color.withValues(alpha: 0.28),
                                width: 3,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (card.useAvatar)
                                  ChildAvatar(
                                    avatar: profile.avatar,
                                    size: 132,
                                    selected: true,
                                  )
                                else if (card.imageAsset != null)
                                  SizedBox(
                                    height: 132,
                                    child: Image.asset(
                                      card.imageAsset!,
                                      fit: BoxFit.contain,
                                    ),
                                  )
                                else
                                  Container(
                                    width: 132,
                                    height: 132,
                                    decoration: BoxDecoration(
                                      color: card.color.withValues(alpha: 0.14),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      card.icon,
                                      size: 74,
                                      color: card.color,
                                    ),
                                  ),
                                const SizedBox(height: 24),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    card.en,
                                    key: const Key('about_me_english_sentence'),
                                    style: theme.textTheme.displaySmall
                                        ?.copyWith(
                                      color: AppConstants.textDark,
                                      fontSize: 34,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                if (card.needsNameHint) ...[
                                  const SizedBox(height: 10),
                                  TextButton.icon(
                                    onPressed: () {
                                      ref.read(speechServiceProvider).stop();
                                      context.push('/profile');
                                    },
                                    icon: const Icon(Icons.edit_rounded),
                                    label: const Text(
                                      'أضف اسمك بالإنجليزية لينطقه التطبيق',
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                SizedBox(
                                  height: AppConstants.minChildTargetSize,
                                  child: TextButton.icon(
                                    key: const Key('about_me_arabic_toggle'),
                                    onPressed: () {
                                      setState(
                                        () => _showArabic = !_showArabic,
                                      );
                                    },
                                    style: TextButton.styleFrom(
                                      backgroundColor: _showArabic
                                          ? card.color.withValues(alpha: 0.14)
                                          : const Color(0xFFF1F5F9),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 22,
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(22),
                                      ),
                                    ),
                                    icon: Icon(
                                      _showArabic
                                          ? Icons.visibility_rounded
                                          : Icons.translate_rounded,
                                      color: card.color,
                                      size: 26,
                                    ),
                                    label: Text(
                                      _showArabic ? card.ar : 'المعنى بالعربية',
                                      style:
                                          theme.textTheme.titleLarge?.copyWith(
                                        color: _showArabic
                                            ? card.color
                                            : AppConstants.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _CircleSpeechButton(
                        key: const Key('about_me_repeat_button'),
                        color: card.color,
                        label: 'استمع مرة أخرى',
                        onTap: () => _speakCard(card, slow: false),
                        child: const Icon(
                          Icons.volume_up_rounded,
                          color: Colors.white,
                          size: 36,
                        ),
                      ),
                      const SizedBox(width: 20),
                      _CircleSpeechButton(
                        key: const Key('about_me_slow_button'),
                        color: AppConstants.accentAmber,
                        label: 'استمع ببطء',
                        onTap: () => _speakCard(card, slow: true),
                        child: const TurtleIcon(
                          size: 36,
                          color: AppConstants.textDark,
                        ),
                      ),
                      const SizedBox(width: 20),
                      _CircleSpeechButton(
                        key: const Key('about_me_play_all_button'),
                        color: _playingFullIntro
                            ? AppConstants.accentCoral
                            : AppConstants.primaryTeal,
                        label: 'استمع لتعريفي كاملاً',
                        onTap: () => _playFullIntroduction(cards),
                        child: Icon(
                          _playingFullIntro
                              ? Icons.stop_rounded
                              : Icons.playlist_play_rounded,
                          color: Colors.white,
                          size: 38,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: AppConstants.minChildTargetSize,
                          child: OutlinedButton.icon(
                            key: const Key('about_me_prev_button'),
                            onPressed: _index > 0
                                ? () => _goToIndex(_index - 1, cards)
                                : null,
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              size: 28,
                            ),
                            label: const Text('السابق'),
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                              side: BorderSide(
                                color: card.color.withValues(alpha: 0.5),
                                width: 2,
                              ),
                              textStyle: const TextStyle(
                                fontFamily: AppConstants.fontFamily,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(
                        width: AppConstants.minChildTargetSpacing,
                      ),
                      Expanded(
                        child: SizedBox(
                          height: AppConstants.minChildTargetSize,
                          child: FilledButton.icon(
                            key: const Key('about_me_next_button'),
                            onPressed: () => _goToIndex(_index + 1, cards),
                            iconAlignment: IconAlignment.end,
                            icon: Icon(
                              _index == cards.length - 1
                                  ? Icons.check_rounded
                                  : Icons.arrow_forward_rounded,
                              size: 28,
                            ),
                            label: Text(
                              _index == cards.length - 1 ? 'إنهاء' : 'التالي',
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: card.color,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleSpeechButton extends StatelessWidget {
  const _CircleSpeechButton({
    super.key,
    required this.color,
    required this.label,
    required this.onTap,
    required this.child,
  });

  final Color color;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: color,
        shape: const CircleBorder(),
        elevation: 3,
        shadowColor: color.withValues(alpha: 0.4),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 72,
            height: 72,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}


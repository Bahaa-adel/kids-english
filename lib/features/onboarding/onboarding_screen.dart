import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../app/widgets/child_avatar.dart';
import '../../core/storage/profile_repository.dart';

/// Onboarding / Profile screen ("عرّفنا بنفسك"):
/// Avatar, optional Arabic/English name, boy/girl, age (4-8), and country/city.
/// Stored locally on the device only.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    super.key,
    this.isEditing = false,
  });

  final bool isEditing;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  String _selectedAvatarId = kAvatarOptions.first.id;
  int _selectedAge = 5;
  String _selectedGender = 'boy';
  String _selectedCountryId = 'egypt';

  late final TextEditingController _nicknameController;
  late final TextEditingController _englishNameController;
  late final TextEditingController _cityController;

  bool _initializedFromSaved = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nicknameController = TextEditingController();
    _englishNameController = TextEditingController();
    _cityController = TextEditingController();
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _englishNameController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _saveAndContinue() async {
    if (_saving) return;
    setState(() => _saving = true);
    await ref.read(profileProvider.notifier).saveProfile(
          avatarId: _selectedAvatarId,
          nickname: _nicknameController.text,
          englishName: _englishNameController.text,
          age: _selectedAge,
          gender: _selectedGender,
          countryId: _selectedCountryId,
          cityEn: _cityController.text,
        );
    if (!mounted) return;
    if (widget.isEditing && context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final saved = profileAsync.asData?.value;
    if (!_initializedFromSaved && saved != null) {
      _initializedFromSaved = true;
      _selectedAvatarId = saved.avatarId;
      _selectedAge = saved.age;
      _selectedGender = saved.gender;
      _selectedCountryId = saved.countryId;
      _nicknameController.text = saved.nickname;
      _englishNameController.text = saved.englishName;
      _cityController.text = saved.cityEn;
    }

    final theme = Theme.of(context);
    final selectedAvatar = findAvatarOption(_selectedAvatarId);

    return Scaffold(
      appBar: widget.isEditing
          ? AppBar(
              title: const Text('بياناتي'),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: ChildAvatar(
                      avatar: selectedAvatar,
                      size: 100,
                      selected: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'أهلاً بك! عرّفنا بنفسك',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: AppConstants.primaryTeal,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'سنستخدم هذه المعلومات لتعليمك كيف تقدّم نفسك بالإنجليزية',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),

                  // 1. Avatar picker
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: AppConstants.minChildTargetSpacing,
                    runSpacing: AppConstants.minChildTargetSpacing,
                    children: [
                      for (final option in kAvatarOptions)
                        Semantics(
                          button: true,
                          selected: option.id == _selectedAvatarId,
                          label: option.labelAr,
                          child: InkWell(
                            key: Key('avatar_option_${option.id}'),
                            onTap: () {
                              setState(() => _selectedAvatarId = option.id);
                            },
                            customBorder: const CircleBorder(),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: ChildAvatar(
                                avatar: option,
                                size: 68,
                                selected: option.id == _selectedAvatarId,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // 2. Names (Arabic + English for TTS)
                  TextField(
                    key: const Key('onboarding_nickname_field'),
                    controller: _nicknameController,
                    maxLength: 20,
                    style: theme.textTheme.titleLarge,
                    decoration: _inputDecoration(
                      hint: 'اسمك بالعربية (اختياري، مثل: آدم)',
                      icon: Icons.face_rounded,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextField(
                      key: const Key('onboarding_english_name_field'),
                      controller: _englishNameController,
                      maxLength: 20,
                      style: theme.textTheme.titleLarge,
                      decoration: _inputDecoration(
                        hint: 'Name in English (e.g. Adam)',
                        icon: Icons.record_voice_over_rounded,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 3. Boy / Girl
                  Text('أنا:', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _SelectableChipButton(
                          key: const Key('gender_boy_button'),
                          label: 'ولد • Boy',
                          icon: Icons.boy_rounded,
                          selected: _selectedGender == 'boy',
                          color: const Color(0xFF3B82F6),
                          onTap: () => setState(() => _selectedGender = 'boy'),
                        ),
                      ),
                      const SizedBox(width: AppConstants.minChildTargetSpacing),
                      Expanded(
                        child: _SelectableChipButton(
                          key: const Key('gender_girl_button'),
                          label: 'بنت • Girl',
                          icon: Icons.girl_rounded,
                          selected: _selectedGender == 'girl',
                          color: const Color(0xFFEC4899),
                          onTap: () => setState(() => _selectedGender = 'girl'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 4. Age (4 - 8)
                  Text('عمري:', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: AppConstants.minChildTargetSpacing,
                    runSpacing: AppConstants.minChildTargetSpacing,
                    children: [
                      for (final age in kSupportedAges)
                        Material(
                          color: _selectedAge == age
                              ? AppConstants.primaryTeal
                              : Colors.white,
                          shape: const CircleBorder(),
                          elevation: _selectedAge == age ? 2 : 0,
                          child: InkWell(
                            key: Key('age_option_$age'),
                            onTap: () => setState(() => _selectedAge = age),
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: AppConstants.minChildTargetSize,
                              height: AppConstants.minChildTargetSize,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppConstants.primaryTeal
                                      .withValues(alpha: 0.4),
                                  width: 2,
                                ),
                              ),
                              child: Text(
                                '$age',
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  color: _selectedAge == age
                                      ? Colors.white
                                      : AppConstants.textDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 5. Country & optional city
                  Text('أسكن في:', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: const Key('onboarding_country_dropdown'),
                    initialValue: _selectedCountryId,
                    decoration: _inputDecoration(
                      hint: 'اختر البلد',
                      icon: Icons.public_rounded,
                    ),
                    items: [
                      for (final c in kCountryOptions)
                        DropdownMenuItem(
                          value: c.id,
                          child: Text('${c.ar} (${c.en})'),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedCountryId = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextField(
                      key: const Key('onboarding_city_field'),
                      controller: _cityController,
                      maxLength: 24,
                      style: theme.textTheme.titleLarge,
                      decoration: _inputDecoration(
                        hint: 'City in English (optional, e.g. Cairo)',
                        icon: Icons.location_city_rounded,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'جميع البيانات تُحفظ على جهازك فقط ولا تُرسل لأي مكان.',
                    style: theme.textTheme.bodyMedium?.copyWith(fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    key: const Key('onboarding_start_button'),
                    onPressed: _saving ? null : _saveAndContinue,
                    icon: const Icon(Icons.play_arrow_rounded, size: 32),
                    label: Text(widget.isEditing ? 'حفظ' : 'ابدأ التعلم'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppConstants.primaryTeal,
                      foregroundColor: Colors.white,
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

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      counterText: '',
      filled: true,
      fillColor: Colors.white,
      prefixIcon: Icon(icon, color: AppConstants.primaryTeal),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(22),
        borderSide: BorderSide(
          color: AppConstants.primaryTeal.withValues(alpha: 0.3),
          width: 2,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(22),
        borderSide: BorderSide(
          color: AppConstants.primaryTeal.withValues(alpha: 0.3),
          width: 2,
        ),
      ),
    );
  }
}

class _SelectableChipButton extends StatelessWidget {
  const _SelectableChipButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected ? color : Colors.white,
      borderRadius: BorderRadius.circular(22),
      elevation: selected ? 2 : 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: AppConstants.minChildTargetSize,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: color.withValues(alpha: 0.5),
              width: 2,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: selected ? Colors.white : color, size: 30),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: selected ? Colors.white : AppConstants.textDark,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

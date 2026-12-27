import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Available child avatars (original mascot + bundled Noto Emoji animals).
@immutable
class AvatarOption {
  const AvatarOption({
    required this.id,
    required this.labelAr,
    this.imageAsset,
    required this.bgColor,
  });

  final String id;
  final String labelAr;
  final String? imageAsset;
  final Color bgColor;
}

const List<AvatarOption> kAvatarOptions = [
  AvatarOption(
    id: 'mascot',
    labelAr: 'العصفور الصديق',
    bgColor: Color(0xFFFFE599),
  ),
  AvatarOption(
    id: 'cat',
    labelAr: 'القطة',
    imageAsset: 'assets/images/animals_cat.png',
    bgColor: Color(0xFFFDE68A),
  ),
  AvatarOption(
    id: 'lion',
    labelAr: 'الأسد',
    imageAsset: 'assets/images/animals_lion.png',
    bgColor: Color(0xFFFED7AA),
  ),
  AvatarOption(
    id: 'rabbit',
    labelAr: 'الأرنب',
    imageAsset: 'assets/images/animals_rabbit.png',
    bgColor: Color(0xFFBBF7D0),
  ),
  AvatarOption(
    id: 'elephant',
    labelAr: 'الفيل',
    imageAsset: 'assets/images/animals_elephant.png',
    bgColor: Color(0xFFBAE6FD),
  ),
  AvatarOption(
    id: 'monkey',
    labelAr: 'القرد',
    imageAsset: 'assets/images/animals_monkey.png',
    bgColor: Color(0xFFE9D5FF),
  ),
];

/// Supported countries for the "I live in ..." self-introduction cards.
@immutable
class CountryOption {
  const CountryOption({
    required this.id,
    required this.en,
    required this.ar,
  });

  final String id;
  final String en;
  final String ar;

  String get clipId => 'intro_live_$id';
}

const List<CountryOption> kCountryOptions = [
  CountryOption(id: 'egypt', en: 'Egypt', ar: 'مصر'),
  CountryOption(id: 'saudi_arabia', en: 'Saudi Arabia', ar: 'السعودية'),
  CountryOption(id: 'uae', en: 'the UAE', ar: 'الإمارات'),
  CountryOption(id: 'jordan', en: 'Jordan', ar: 'الأردن'),
  CountryOption(id: 'kuwait', en: 'Kuwait', ar: 'الكويت'),
  CountryOption(id: 'qatar', en: 'Qatar', ar: 'قطر'),
  CountryOption(id: 'morocco', en: 'Morocco', ar: 'المغرب'),
  CountryOption(id: 'algeria', en: 'Algeria', ar: 'الجزائر'),
  CountryOption(id: 'tunisia', en: 'Tunisia', ar: 'تونس'),
  CountryOption(id: 'iraq', en: 'Iraq', ar: 'العراق'),
  CountryOption(id: 'palestine', en: 'Palestine', ar: 'فلسطين'),
  CountryOption(id: 'lebanon', en: 'Lebanon', ar: 'لبنان'),
  CountryOption(id: 'oman', en: 'Oman', ar: 'عُمان'),
  CountryOption(id: 'bahrain', en: 'Bahrain', ar: 'البحرين'),
  CountryOption(id: 'sudan', en: 'Sudan', ar: 'السودان'),
  CountryOption(id: 'libya', en: 'Libya', ar: 'ليبيا'),
];

const List<int> kSupportedAges = [4, 5, 6, 7, 8];

String ageToEnglishWord(int age) {
  return switch (age) {
    4 => 'four',
    5 => 'five',
    6 => 'six',
    7 => 'seven',
    8 => 'eight',
    _ => '$age',
  };
}

AvatarOption findAvatarOption(String id) {
  for (final option in kAvatarOptions) {
    if (option.id == id) return option;
  }
  return kAvatarOptions.first;
}

CountryOption findCountryOption(String id) {
  for (final option in kCountryOptions) {
    if (option.id == id) return option;
  }
  return kCountryOptions.first;
}

/// Child profile stored locally on the device only (never transmitted).
@immutable
class ChildProfile {
  const ChildProfile({
    this.version = 1,
    this.avatarId = 'mascot',
    this.nickname = '',
    this.englishName = '',
    this.age = 5,
    this.gender = 'boy',
    this.countryId = 'egypt',
    this.cityEn = '',
    this.onboardingCompleted = false,
  });

  final int version;
  final String avatarId;
  final String nickname;
  final String englishName;
  final int age;
  final String gender; // 'boy' or 'girl'
  final String countryId;
  final String cityEn;
  final bool onboardingCompleted;

  AvatarOption get avatar => findAvatarOption(avatarId);
  CountryOption get country => findCountryOption(countryId);

  /// Best English name to speak in "My name is ...".
  String get spokenEnglishName {
    if (englishName.trim().isNotEmpty) return englishName.trim();
    final nick = nickname.trim();
    if (nick.isNotEmpty && RegExp(r'^[A-Za-z\s-]+$').hasMatch(nick)) {
      return nick;
    }
    return '';
  }

  ChildProfile copyWith({
    String? avatarId,
    String? nickname,
    String? englishName,
    int? age,
    String? gender,
    String? countryId,
    String? cityEn,
    bool? onboardingCompleted,
  }) {
    return ChildProfile(
      version: version,
      avatarId: avatarId ?? this.avatarId,
      nickname: nickname ?? this.nickname,
      englishName: englishName ?? this.englishName,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      countryId: countryId ?? this.countryId,
      cityEn: cityEn ?? this.cityEn,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'avatarId': avatarId,
        'nickname': nickname,
        'englishName': englishName,
        'age': age,
        'gender': gender,
        'countryId': countryId,
        'cityEn': cityEn,
        'onboardingCompleted': onboardingCompleted,
      };

  factory ChildProfile.fromJson(Map<String, dynamic> json) {
    final parsedAge = json['age'] is int ? json['age'] as int : 5;
    final safeAge = kSupportedAges.contains(parsedAge) ? parsedAge : 5;
    final parsedGender = (json['gender'] as String? ?? 'boy').trim();
    return ChildProfile(
      version: json['version'] is int ? json['version'] as int : 1,
      avatarId: (json['avatarId'] as String? ?? 'mascot').trim(),
      nickname: (json['nickname'] as String? ?? '').trim(),
      englishName: (json['englishName'] as String? ?? '').trim(),
      age: safeAge,
      gender: parsedGender == 'girl' ? 'girl' : 'boy',
      countryId: (json['countryId'] as String? ?? 'egypt').trim(),
      cityEn: (json['cityEn'] as String? ?? '').trim(),
      onboardingCompleted: json['onboardingCompleted'] == true,
    );
  }
}

/// Persists [ChildProfile] as versioned JSON in `shared_preferences`.
class ProfileRepository {
  static const String _storageKey = 'kids_english_profile_v1';

  Future<ChildProfile> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return const ChildProfile();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ChildProfile.fromJson(decoded);
      }
    } catch (_) {
      // Corrupt or older data falls back safely to defaults.
    }
    return const ChildProfile();
  }

  Future<void> save(ChildProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(profile.toJson()));
  }
}

class ProfileNotifier extends AsyncNotifier<ChildProfile> {
  @override
  Future<ChildProfile> build() {
    return ref.read(profileRepositoryProvider).load();
  }

  Future<void> saveProfile({
    required String avatarId,
    required String nickname,
    String englishName = '',
    int age = 5,
    String gender = 'boy',
    String countryId = 'egypt',
    String cityEn = '',
  }) async {
    final updated = ChildProfile(
      avatarId: avatarId,
      nickname: nickname.trim(),
      englishName: englishName.trim(),
      age: kSupportedAges.contains(age) ? age : 5,
      gender: gender == 'girl' ? 'girl' : 'boy',
      countryId: countryId,
      cityEn: cityEn.trim(),
      onboardingCompleted: true,
    );
    await ref.read(profileRepositoryProvider).save(updated);
    state = AsyncData(updated);
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository();
});

final profileProvider =
    AsyncNotifierProvider<ProfileNotifier, ChildProfile>(ProfileNotifier.new);

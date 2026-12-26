import 'package:flutter/material.dart';

/// The small interface behind the Home assistant. Release 1 deliberately uses
/// local content so the offline demo never depends on an AI provider.
abstract interface class AssistantService {
  Future<AssistantReply> answer(String question);
}

@immutable
class AssistantReply {
  const AssistantReply({required this.text, this.matches = const []});

  final String text;
  final List<HomeSpecialist> matches;
}

@immutable
class HomeSpecialist {
  const HomeSpecialist({
    required this.id,
    required this.name,
    required this.skill,
    required this.asset,
    required this.color,
  });

  final String id;
  final String name;
  final String skill;
  final String asset;
  final Color color;
}

const homeSpecialists = <HomeSpecialist>[
  HomeSpecialist(
    id: 'icon',
    name: 'Icon',
    skill: 'Branding',
    asset: 'assets/specialists/av-branding.jpg',
    color: Color(0xFFF97316),
  ),
  HomeSpecialist(
    id: 'nexa',
    name: 'Nexa',
    skill: 'UI/UX',
    asset: 'assets/specialists/av-uiux.jpg',
    color: Color(0xFF8B5CF6),
  ),
  HomeSpecialist(
    id: 'aksel',
    name: 'Aksel',
    skill: 'Web',
    asset: 'assets/specialists/av-web.jpg',
    color: Color(0xFF14B8A6),
  ),
  HomeSpecialist(
    id: 'lyra',
    name: 'Lyra',
    skill: 'Decks',
    asset: 'assets/specialists/av-presentation.jpg',
    color: Color(0xFFDB2777),
  ),
  HomeSpecialist(
    id: 'victor',
    name: 'Victor',
    skill: 'Print',
    asset: 'assets/specialists/av-print.jpg',
    color: Color(0xFF7C3AED),
  ),
  HomeSpecialist(
    id: 'ziva',
    name: 'Ziva',
    skill: 'Motion',
    asset: 'assets/specialists/av-motion.jpg',
    color: Color(0xFFA855F7),
  ),
  HomeSpecialist(
    id: 'jinpark',
    name: 'Jinpark',
    skill: 'Video',
    asset: 'assets/specialists/av-video.jpg',
    color: Color(0xFFE11D48),
  ),
  HomeSpecialist(
    id: 'nero',
    name: 'Nero',
    skill: 'Graphics',
    asset: 'assets/specialists/av-graphic.jpg',
    color: Color(0xFF6D28D9),
  ),
  HomeSpecialist(
    id: 'blaze',
    name: 'Blaze',
    skill: 'Illustration',
    asset: 'assets/specialists/av-illustration.jpg',
    color: Color(0xFF3B82F6),
  ),
  HomeSpecialist(
    id: 'knox',
    name: 'Knox',
    skill: 'Social',
    asset: 'assets/specialists/av-social.jpg',
    color: Color(0xFFFB923C),
  ),
  HomeSpecialist(
    id: 'nova',
    name: 'Nova',
    skill: 'Advertising',
    asset: 'assets/specialists/av-advertising.jpg',
    color: Color(0xFFF59E0B),
  ),
  HomeSpecialist(
    id: 'zora',
    name: 'Zora',
    skill: 'Ecommerce',
    asset: 'assets/specialists/av-ecommerce.jpg',
    color: Color(0xFF22C55E),
  ),
  HomeSpecialist(
    id: 'jacks',
    name: 'Jacks',
    skill: 'Email',
    asset: 'assets/specialists/av-email.jpg',
    color: Color(0xFF2563EB),
  ),
  HomeSpecialist(
    id: 'goldie',
    name: 'Goldie',
    skill: 'Fashion',
    asset: 'assets/specialists/av-fashion.jpg',
    color: Color(0xFFEAB308),
  ),
];

/// Stable character-to-clip mapping. A null value deliberately uses the
/// existing rectangular Services artwork until that specialist's clip lands.
const characterVideoAssets = <String, String?>{
  'icon': null,
  'nexa': 'assets/character_videos/nexa.mp4',
  'aksel': 'assets/character_videos/aksel.mp4',
  'lyra': 'assets/character_videos/lyra.mp4',
  'victor': 'assets/character_videos/victor.mp4',
  'ziva': 'assets/character_videos/ziva.mp4',
  'jinpark': 'assets/character_videos/jinpark.mp4',
  'nero': 'assets/character_videos/nero.mp4',
  'blaze': 'assets/character_videos/blaze.mp4',
  'knox': 'assets/character_videos/knox.MP4',
  'nova': 'assets/character_videos/nova_center_popup.mp4',
  'zora': 'assets/character_videos/zora.mp4',
  'jacks': 'assets/character_videos/jacks.mov',
  'goldie': 'assets/character_videos/goldie.mp4',
};

String? videoAssetFor(HomeSpecialist specialist) =>
    characterVideoAssets[specialist.id];

class LocalAssistantService implements AssistantService {
  const LocalAssistantService();

  static final _keywords = <String, RegExp>{
    'Icon': RegExp(r'\b(?:logos?|brand|identity)\b'),
    'Nexa': RegExp(r'\b(?:apps?|ux|ui|screens?)\b'),
    'Aksel': RegExp(r'\b(?:websites?|landing pages?)\b'),
    'Lyra': RegExp(r'\b(?:presentations?|slides?|pitches?)\b'),
    'Victor': RegExp(r'\b(?:brochures?|editorial|magazines?)\b'),
    'Ziva': RegExp(r'\banimat\w*\b'),
    'Jinpark': RegExp(r'\b(?:films?|youtube)\b'),
    'Blaze': RegExp(r'\b(?:illustrat\w*|drawings?)\b'),
    'Knox': RegExp(r'\b(?:instagram|tiktok|posts?|reels?)\b'),
    'Nova': RegExp(r'\b(?:ads?|campaigns?|marketing)\b'),
    'Zora': RegExp(r'\b(?:shops?|stores?|e-commerce)\b'),
    'Jacks': RegExp(r'\bnewsletters?\b'),
    'Goldie': RegExp(r'\b(?:apparel|clothing)\b'),
  };

  @override
  Future<AssistantReply> answer(String question) async {
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    final normalized = question.toLowerCase();
    final matches = homeSpecialists
        .where(
          (specialist) =>
              normalized.contains(specialist.name.toLowerCase()) ||
              normalized.contains(specialist.skill.toLowerCase()) ||
              (_keywords[specialist.name]?.hasMatch(normalized) ?? false),
        )
        .toList();
    if (matches.isEmpty) {
      return const AssistantReply(
        text:
            'I can help you explore ClicksOne services. Try asking about branding, web, video, social, or UI/UX.',
      );
    }
    final first = matches.first;
    return AssistantReply(
      text:
          '${first.name} is a good match for $question. ${first.name} focuses on ${first.skill}; you can review the available service options next.',
      matches: matches,
    );
  }
}

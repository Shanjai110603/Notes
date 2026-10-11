import 'package:flutter/material.dart';

/// Design tokens and semantic color definitions inspired by
/// Google Keep, Notion, and Samsung Notes One UI.
class AppColors {
  // Brand accents (Warm Amber-Coral & Samsung One UI Indigo)
  static const Color primaryLight = Color(0xFFE65100); // Warm Sunset Amber
  static const Color primaryDark = Color(0xFFFF9E80); // Soft Coral Glow
  static const Color secondaryLight = Color(0xFF2563EB); // Notion Royal Blue
  static const Color secondaryDark = Color(0xFF60A5FA);

  // Surfaces - Notion Paper Light Mode
  static const Color backgroundLight = Color(
    0xFFFBFBFA,
  ); // Notion Off-white paper
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceVariantLight = Color(0xFFF1F1EF);
  static const Color borderLight = Color(0xFFE5E5E3);
  static const Color textPrimaryLight = Color(
    0xFF2F3437,
  ); // Notion high-contrast ink
  static const Color textSecondaryLight = Color(0xFF787774);

  // Surfaces - Notion / Samsung One UI Obsidian Dark Mode
  static const Color backgroundDark = Color(0xFF141414); // Deep OLED dark
  static const Color surfaceDark = Color(0xFF1E1E1E); // Elevated card surface
  static const Color surfaceVariantDark = Color(0xFF2A2A2A);
  static const Color borderDark = Color(0xFF2E2E2E);
  static const Color textPrimaryDark = Color(0xFFFFFFFF);
  static const Color textSecondaryDark = Color(0xFF9E9E9E);

  // AMOLED Black Mode
  static const Color backgroundAmoled = Color(0xFF000000);
  static const Color surfaceAmoled = Color(0xFF111111);
  static const Color surfaceVariantAmoled = Color(0xFF1E1E1E);
  static const Color borderAmoled = Color(0xFF262626);

  // Callout / Admonition Accent Colors (Notion style)
  static const Color calloutNote = Color(0xFF2563EB); // Blue
  static const Color calloutTip = Color(0xFF10B981); // Emerald
  static const Color calloutWarning = Color(0xFFF59E0B); // Amber
  static const Color calloutImportant = Color(0xFF8B5CF6); // Purple
  static const Color calloutCaution = Color(0xFFEF4444); // Red

  // Google Keep Inspired Card Color Palette (12 Curated Tones)
  static const List<ColorOption> noteColorsLight = [
    ColorOption(id: 'default', name: 'Default', color: Colors.transparent),
    ColorOption(id: 'peach', name: 'Peach', color: Color(0xFFFFE0B2)),
    ColorOption(id: 'sand', name: 'Sand', color: Color(0xFFFFF9C4)),
    ColorOption(id: 'mint', name: 'Mint', color: Color(0xFFC8E6C9)),
    ColorOption(id: 'sage', name: 'Sage', color: Color(0xFFE0F2F1)),
    ColorOption(id: 'fog', name: 'Fog', color: Color(0xFFE1F5FE)),
    ColorOption(id: 'storm', name: 'Storm', color: Color(0xFFE8EAF6)),
    ColorOption(id: 'dusk', name: 'Dusk', color: Color(0xFFEDE7F6)),
    ColorOption(id: 'blossom', name: 'Blossom', color: Color(0xFFFCE4EC)),
    ColorOption(id: 'clay', name: 'Clay', color: Color(0xFFFFCCBC)),
    ColorOption(id: 'chalk', name: 'Chalk', color: Color(0xFFECEFF1)),
    ColorOption(id: 'coral', name: 'Coral', color: Color(0xFFFFCDD2)),
  ];

  static const List<ColorOption> noteColorsDark = [
    ColorOption(id: 'default', name: 'Default', color: Colors.transparent),
    ColorOption(id: 'peach', name: 'Peach', color: Color(0xFF3E2314)),
    ColorOption(id: 'sand', name: 'Sand', color: Color(0xFF383214)),
    ColorOption(id: 'mint', name: 'Mint', color: Color(0xFF163824)),
    ColorOption(id: 'sage', name: 'Sage', color: Color(0xFF153835)),
    ColorOption(id: 'fog', name: 'Fog', color: Color(0xFF152E3E)),
    ColorOption(id: 'storm', name: 'Storm', color: Color(0xFF1E2442)),
    ColorOption(id: 'dusk', name: 'Dusk', color: Color(0xFF2C1E3E)),
    ColorOption(id: 'blossom', name: 'Blossom', color: Color(0xFF3A1828)),
    ColorOption(id: 'clay', name: 'Clay', color: Color(0xFF3E1D16)),
    ColorOption(id: 'chalk', name: 'Chalk', color: Color(0xFF24292D)),
    ColorOption(id: 'coral', name: 'Coral', color: Color(0xFF3B181A)),
  ];

  static Color getNoteColor(String? colorId, bool isDark) {
    if (colorId == null || colorId == 'default') return Colors.transparent;
    final list = isDark ? noteColorsDark : noteColorsLight;
    final match = list.firstWhere(
      (c) => c.id == colorId,
      orElse: () => list.first,
    );
    return match.color;
  }
}

class ColorOption {
  final String id;
  final String name;
  final Color color;

  const ColorOption({
    required this.id,
    required this.name,
    required this.color,
  });
}

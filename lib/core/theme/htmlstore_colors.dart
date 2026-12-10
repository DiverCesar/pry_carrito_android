import 'package:flutter/material.dart';

class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

class AppRadius {
  AppRadius._();

  static const double card = 12;
  static const double modal = 16;
  static const double pill = 999;
}

@immutable
class HtmlStoreColors extends ThemeExtension<HtmlStoreColors> {
  const HtmlStoreColors({
    required this.scaffoldBg,
    required this.cardSurface,
    required this.elevatedSurface,
    required this.hairline,
    required this.brandWine,
    required this.brandWinePressed,
    required this.textPrimary,
    required this.textSecondary,
    required this.success,
    required this.warning,
    required this.danger,
    required this.sheenHighlight,
  });

  final Color scaffoldBg;
  final Color cardSurface;
  final Color elevatedSurface;
  final Color hairline;
  final Color brandWine;
  final Color brandWinePressed;
  final Color textPrimary;
  final Color textSecondary;
  final Color success;
  final Color warning;
  final Color danger;
  final Color sheenHighlight;

  static const light = HtmlStoreColors(
    scaffoldBg: Color(0xFFF7F7F8),
    cardSurface: Color(0xFFFFFFFF),
    elevatedSurface: Color(0xFFFFFFFF),
    hairline: Color(0xFFE6E6EA),
    brandWine: Color(0xFF8E1C3A),
    brandWinePressed: Color(0xFF72142D),
    textPrimary: Color(0xFF111114),
    textSecondary: Color(0xFF5C5C66),
    success: Color(0xFF15803D),
    warning: Color(0xFFB45309),
    danger: Color(0xFFB91C1C),
    sheenHighlight: Color(0x338E1C3A),
  );

  static const dark = HtmlStoreColors(
    scaffoldBg: Color(0xFF0A0A0C),
    cardSurface: Color(0xFF141417),
    elevatedSurface: Color(0xFF1C1C21),
    hairline: Color(0xFF2A2A32),
    brandWine: Color(0xFFB8294F),
    brandWinePressed: Color(0xFF9C2041),
    textPrimary: Color(0xFFF4F4F6),
    textSecondary: Color(0xFF9A9AA6),
    success: Color(0xFF22C55E),
    warning: Color(0xFFD09641),
    danger: Color(0xFFEF4444),
    sheenHighlight: Color(0x44FFFFFF),
  );

  @override
  HtmlStoreColors copyWith({
    Color? scaffoldBg,
    Color? cardSurface,
    Color? elevatedSurface,
    Color? hairline,
    Color? brandWine,
    Color? brandWinePressed,
    Color? textPrimary,
    Color? textSecondary,
    Color? success,
    Color? warning,
    Color? danger,
    Color? sheenHighlight,
  }) {
    return HtmlStoreColors(
      scaffoldBg: scaffoldBg ?? this.scaffoldBg,
      cardSurface: cardSurface ?? this.cardSurface,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      hairline: hairline ?? this.hairline,
      brandWine: brandWine ?? this.brandWine,
      brandWinePressed: brandWinePressed ?? this.brandWinePressed,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      sheenHighlight: sheenHighlight ?? this.sheenHighlight,
    );
  }

  @override
  HtmlStoreColors lerp(ThemeExtension<HtmlStoreColors>? other, double t) {
    if (other is! HtmlStoreColors) return this;
    return HtmlStoreColors(
      scaffoldBg: Color.lerp(scaffoldBg, other.scaffoldBg, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      brandWine: Color.lerp(brandWine, other.brandWine, t)!,
      brandWinePressed: Color.lerp(brandWinePressed, other.brandWinePressed, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      sheenHighlight: Color.lerp(sheenHighlight, other.sheenHighlight, t)!,
    );
  }
}

extension HtmlStoreThemeLookup on BuildContext {
  HtmlStoreColors get storeColors =>
      Theme.of(this).extension<HtmlStoreColors>() ?? HtmlStoreColors.light;
}

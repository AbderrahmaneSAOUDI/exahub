import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// Semantic optical profile for a [LiquidGlassSurface].
enum LiquidGlassVariant {
  surface,
  card,
  elevated,
  control,
  field,
  sheet,
  dialog,
  pillPrimary,
  pillSecondary,
  pillDestructive,
}

/// Centralized optical configuration for a 3D Liquid Glass surface.
@immutable
class LiquidGlassMaterial {
  const LiquidGlassMaterial({
    required this.fillGradient,
    required this.borderGradient,
    required this.topSheenColor,
    required this.bottomRimColor,
    required this.innerShadowColor,
    required this.shadows,
    required this.blurSigma,
    required this.borderWidth,
    this.specularIntensity = 1.0,
    this.sheenHeightFraction = 0.44,
    this.useTopGlossBand = false,
  });

  final Gradient fillGradient;
  final Gradient borderGradient;
  final Color topSheenColor;
  final Color bottomRimColor;
  final Color innerShadowColor;
  final List<BoxShadow> shadows;
  final double blurSigma;
  final double borderWidth;
  final double specularIntensity;
  final double sheenHeightFraction;
  final bool useTopGlossBand;

  /// Resolves theme-aware optical layers matching the reference screenshots.
  factory LiquidGlassMaterial.resolve(
    BuildContext context,
    LiquidGlassVariant variant, {
    double? blurOverride,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final material = switch ((variant, dark)) {
      // Primary 3D glossy blue-to-navy action surface (light)
      (LiquidGlassVariant.pillPrimary, false) => LiquidGlassMaterial(
        fillGradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2D6BB0), Color(0xFF133F82), Color(0xFF011047)],
          stops: [0.0, 0.48, 1.0],
        ),
        borderGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.62),
            const Color(0xFF7CB7EC).withValues(alpha: 0.34),
            ExaColors.navy.withValues(alpha: 0.45),
          ],
        ),
        topSheenColor: Colors.white.withValues(alpha: 0.25),
        bottomRimColor: const Color(0xFF4F93D6).withValues(alpha: 0.24),
        innerShadowColor: const Color(0xFF000720).withValues(alpha: 0.25),
        shadows: [
          BoxShadow(
            color: ExaColors.navy.withValues(alpha: 0.22),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: ExaColors.blue.withValues(alpha: 0.14),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
        blurSigma: 0,
        borderWidth: 0.85,
        sheenHeightFraction: 0.48,
        useTopGlossBand: true,
      ),
      // Primary 3D glossy blue-to-navy action surface (dark)
      (LiquidGlassVariant.pillPrimary, true) => LiquidGlassMaterial(
        fillGradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3376B3), Color(0xFF1A4B85), Color(0xFF0A244A)],
          stops: [0.0, 0.50, 1.0],
        ),
        borderGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFD6EEFF).withValues(alpha: 0.58),
            const Color(0xFF88C4F2).withValues(alpha: 0.30),
            const Color(0xFF1E578C).withValues(alpha: 0.34),
          ],
        ),
        topSheenColor: const Color(0xFFDDF1FF).withValues(alpha: 0.24),
        bottomRimColor: const Color(0xFF5CA8E4).withValues(alpha: 0.26),
        innerShadowColor: const Color(0xFF030B18).withValues(alpha: 0.32),
        shadows: [
          BoxShadow(
            color: const Color(0xFF020712).withValues(alpha: 0.52),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
          BoxShadow(
            color: ExaColors.blue.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
        blurSigma: 0,
        borderWidth: 0.9,
        sheenHeightFraction: 0.48,
        useTopGlossBand: true,
      ),
      // Destructive 3D glossy burgundy action surface
      (LiquidGlassVariant.pillDestructive, _) => LiquidGlassMaterial(
        fillGradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF91312E), Color(0xFF5D100E), Color(0xFF330302)],
          stops: [0.0, 0.50, 1.0],
        ),
        borderGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFFD0CE).withValues(alpha: 0.48),
            const Color(0xFFC26460).withValues(alpha: 0.28),
            const Color(0xFF360302).withValues(alpha: 0.40),
          ],
        ),
        topSheenColor: const Color(0xFFFFDFDD).withValues(alpha: 0.22),
        bottomRimColor: const Color(0xFFB85450).withValues(alpha: 0.22),
        innerShadowColor: const Color(0xFF1A0101).withValues(alpha: 0.34),
        shadows: [
          BoxShadow(
            color: ExaColors.burgundy.withValues(alpha: dark ? 0.55 : 0.30),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
        blurSigma: 0,
        borderWidth: 0.9,
        sheenHeightFraction: 0.48,
        useTopGlossBand: true,
      ),
      // Bottom sheet / modal heavy frosted Liquid Glass
      (LiquidGlassVariant.sheet || LiquidGlassVariant.dialog, false) =>
        LiquidGlassMaterial(
          fillGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.80),
              const Color(0xFFE7F2FC).withValues(alpha: 0.68),
              const Color(0xFFD0E3F5).withValues(alpha: 0.76),
            ],
          ),
          borderGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.98),
              const Color(0xFFD8EAF9).withValues(alpha: 0.78),
              const Color(0xFF9EBCD8).withValues(alpha: 0.48),
              const Color(0xFF6B92B6).withValues(alpha: 0.40),
            ],
          ),
          topSheenColor: Colors.white.withValues(alpha: 0.76),
          bottomRimColor: const Color(0xFF8FB4D8).withValues(alpha: 0.24),
          innerShadowColor: const Color(0xFF537BA0).withValues(alpha: 0.12),
          shadows: [
            BoxShadow(
              color: ExaColors.navy.withValues(alpha: 0.18),
              blurRadius: 32,
              offset: const Offset(0, -8),
            ),
            BoxShadow(
              color: const Color(0xFF3E6A99).withValues(alpha: 0.10),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
          blurSigma: 24,
          borderWidth: 1.1,
          sheenHeightFraction: 0.28,
        ),
      (LiquidGlassVariant.sheet || LiquidGlassVariant.dialog, true) =>
        LiquidGlassMaterial(
          fillGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF15273D).withValues(alpha: 0.68),
              const Color(0xFF0A1626).withValues(alpha: 0.72),
              const Color(0xFF1D0D14).withValues(alpha: 0.62),
            ],
          ),
          borderGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFD8EEFF).withValues(alpha: 0.42),
              Colors.white.withValues(alpha: 0.26),
              const Color(0xFF7CB4DE).withValues(alpha: 0.16),
              const Color(0xFFD49290).withValues(alpha: 0.18),
            ],
          ),
          topSheenColor: Colors.white.withValues(alpha: 0.14),
          bottomRimColor: const Color(0xFF9AC5E8).withValues(alpha: 0.08),
          innerShadowColor: Colors.black.withValues(alpha: 0.28),
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.48),
              blurRadius: 30,
              offset: const Offset(0, -8),
            ),
          ],
          blurSigma: 22,
          borderWidth: 0.95,
          sheenHeightFraction: 0.22,
        ),
      // Floating circular buttons, segmented outer capsules, popup menus
      (LiquidGlassVariant.control || LiquidGlassVariant.elevated, false) =>
        LiquidGlassMaterial(
          fillGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.78),
              const Color(0xFFDFEDF9).withValues(alpha: 0.52),
              const Color(0xFFC5DCF1).withValues(alpha: 0.66),
            ],
          ),
          borderGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.98),
              const Color(0xFFD6E8F8).withValues(alpha: 0.70),
              Colors.white.withValues(alpha: 0.72),
              const Color(0xFF6E95B9).withValues(alpha: 0.48),
            ],
          ),
          topSheenColor: Colors.white.withValues(alpha: 0.88),
          bottomRimColor: const Color(0xFF7CA7CE).withValues(alpha: 0.28),
          innerShadowColor: const Color(0xFF4F789F).withValues(alpha: 0.12),
          shadows: [
            BoxShadow(
              color: ExaColors.navy.withValues(alpha: 0.13),
              blurRadius: 20,
              offset: const Offset(0, 7),
            ),
            BoxShadow(
              color: const Color(0xFF28558A).withValues(alpha: 0.08),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
          blurSigma: 16,
          borderWidth: 1.1,
          sheenHeightFraction: 0.46,
        ),
      (LiquidGlassVariant.control || LiquidGlassVariant.elevated, true) =>
        LiquidGlassMaterial(
          fillGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF1F3E5F).withValues(alpha: 0.56),
              const Color(0xFF0A1D33).withValues(alpha: 0.58),
              const Color(0xFF0D2842).withValues(alpha: 0.48),
            ],
          ),
          borderGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFD2EAFF).withValues(alpha: 0.48),
              Colors.white.withValues(alpha: 0.24),
              const Color(0xFF77B4DF).withValues(alpha: 0.24),
              Colors.white.withValues(alpha: 0.16),
            ],
          ),
          topSheenColor: const Color(0xFFD6ECFF).withValues(alpha: 0.20),
          bottomRimColor: const Color(0xFF7CB8E5).withValues(alpha: 0.12),
          innerShadowColor: Colors.black.withValues(alpha: 0.26),
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.36),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
          blurSigma: 14,
          borderWidth: 0.9,
          sheenHeightFraction: 0.42,
        ),
      // Secondary frosted pill button
      (LiquidGlassVariant.pillSecondary, false) => LiquidGlassMaterial(
        fillGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.76),
            const Color(0xFFDDEDF9).withValues(alpha: 0.56),
            const Color(0xFFC8DFF2).withValues(alpha: 0.68),
          ],
        ),
        borderGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.98),
            const Color(0xFFD6E8F8).withValues(alpha: 0.68),
            Colors.white.withValues(alpha: 0.76),
            const Color(0xFF7298BC).withValues(alpha: 0.46),
          ],
        ),
        topSheenColor: Colors.white.withValues(alpha: 0.80),
        bottomRimColor: const Color(0xFF7CA7CE).withValues(alpha: 0.24),
        innerShadowColor: const Color(0xFF4F789F).withValues(alpha: 0.10),
        shadows: [
          BoxShadow(
            color: ExaColors.navy.withValues(alpha: 0.11),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: const Color(0xFF28558A).withValues(alpha: 0.06),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
        blurSigma: 12,
        borderWidth: 1.05,
        sheenHeightFraction: 0.46,
      ),
      (LiquidGlassVariant.pillSecondary, true) => LiquidGlassMaterial(
        fillGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF142840).withValues(alpha: 0.56),
            const Color(0xFF061324).withValues(alpha: 0.60),
            const Color(0xFF091D31).withValues(alpha: 0.46),
          ],
        ),
        borderGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFCDE7FF).withValues(alpha: 0.40),
            Colors.white.withValues(alpha: 0.20),
            const Color(0xFF71B0DF).withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0.14),
          ],
        ),
        topSheenColor: const Color(0xFFD6ECFF).withValues(alpha: 0.14),
        bottomRimColor: const Color(0xFF7CB8E5).withValues(alpha: 0.08),
        innerShadowColor: Colors.black.withValues(alpha: 0.24),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
        blurSigma: 10,
        borderWidth: 0.85,
        sheenHeightFraction: 0.44,
      ),
      // Input fields & dropdowns (lighter, recessed frosted glass)
      (LiquidGlassVariant.field, false) => LiquidGlassMaterial(
        fillGradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFC8DCEF).withValues(alpha: 0.56),
            const Color(0xFFE6F0FA).withValues(alpha: 0.68),
            const Color(0xFFD7E7F6).withValues(alpha: 0.66),
          ],
        ),
        borderGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF7FA4C7).withValues(alpha: 0.42),
            const Color(0xFFC8DFF2).withValues(alpha: 0.62),
            Colors.white.withValues(alpha: 0.96),
          ],
        ),
        topSheenColor: Colors.white.withValues(alpha: 0.34),
        bottomRimColor: Colors.white.withValues(alpha: 0.52),
        innerShadowColor: const Color(0xFF476F95).withValues(alpha: 0.14),
        shadows: [
          BoxShadow(
            color: ExaColors.navy.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
        blurSigma: 0,
        borderWidth: 1.0,
        sheenHeightFraction: 0.30,
      ),
      (LiquidGlassVariant.field, true) => LiquidGlassMaterial(
        fillGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF10243A).withValues(alpha: 0.56),
            const Color(0xFF071425).withValues(alpha: 0.62),
            const Color(0xFF091B30).withValues(alpha: 0.54),
          ],
        ),
        borderGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFC4E1FA).withValues(alpha: 0.34),
            Colors.white.withValues(alpha: 0.16),
            const Color(0xFF72B0DE).withValues(alpha: 0.24),
          ],
        ),
        topSheenColor: const Color(0xFFD2EAFF).withValues(alpha: 0.09),
        bottomRimColor: const Color(0xFF72B0DE).withValues(alpha: 0.07),
        innerShadowColor: Colors.black.withValues(alpha: 0.30),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
        blurSigma: 0,
        borderWidth: 0.85,
        sheenHeightFraction: 0.32,
      ),
      // Scrolling row cards & standard surfaces (crisp luminous daylight crystal)
      (LiquidGlassVariant.card || LiquidGlassVariant.surface, false) =>
        LiquidGlassMaterial(
          fillGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.78),
              const Color(0xFFE9F3FC).withValues(alpha: 0.52),
              const Color(0xFFD1E4F5).withValues(alpha: 0.62),
            ],
          ),
          borderGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.99),
              const Color(0xFFD8EAF9).withValues(alpha: 0.74),
              Colors.white.withValues(alpha: 0.80),
              const Color(0xFF779EC2).withValues(alpha: 0.42),
            ],
          ),
          topSheenColor: Colors.white.withValues(alpha: 0.74),
          bottomRimColor: const Color(0xFF81A9CE).withValues(alpha: 0.22),
          innerShadowColor: const Color(0xFF4F789F).withValues(alpha: 0.07),
          shadows: [
            BoxShadow(
              color: ExaColors.navy.withValues(alpha: 0.085),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: const Color(0xFF28558A).withValues(alpha: 0.05),
              blurRadius: 4,
              offset: const Offset(0, 1.5),
            ),
          ],
          blurSigma: 0,
          borderWidth: 1.05,
          sheenHeightFraction: 0.42,
        ),
      (LiquidGlassVariant.card || LiquidGlassVariant.surface, true) =>
        LiquidGlassMaterial(
          fillGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF172F4A).withValues(alpha: 0.44),
              const Color(0xFF071527).withValues(alpha: 0.48),
              const Color(0xFF0A223A).withValues(alpha: 0.38),
            ],
          ),
          borderGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFCDE7FF).withValues(alpha: 0.38),
              Colors.white.withValues(alpha: 0.22),
              const Color(0xFF75B2DF).withValues(alpha: 0.24),
              Colors.white.withValues(alpha: 0.13),
            ],
          ),
          topSheenColor: const Color(0xFFD6ECFF).withValues(alpha: 0.13),
          bottomRimColor: const Color(0xFF78B4E1).withValues(alpha: 0.09),
          innerShadowColor: Colors.black.withValues(alpha: 0.22),
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.30),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
          blurSigma: 0,
          borderWidth: 0.85,
          sheenHeightFraction: 0.36,
        ),
    };

    if (blurOverride == null) return material;
    return LiquidGlassMaterial(
      fillGradient: material.fillGradient,
      borderGradient: material.borderGradient,
      topSheenColor: material.topSheenColor,
      bottomRimColor: material.bottomRimColor,
      innerShadowColor: material.innerShadowColor,
      shadows: material.shadows,
      blurSigma: blurOverride,
      borderWidth: material.borderWidth,
      specularIntensity: material.specularIntensity,
      sheenHeightFraction: material.sheenHeightFraction,
      useTopGlossBand: material.useTopGlossBand,
    );
  }
}

/// Caches the compiled ambient fragment shader once across the entire app.
class _AmbientShaderCache {
  static FragmentProgram? _program;
  static Future<FragmentProgram?>? _loading;

  static FragmentProgram? get program => _program;

  static Future<FragmentProgram?> ensureLoaded() {
    if (_program != null) return Future.value(_program);
    return _loading ??= _loadShader();
  }

  static Future<FragmentProgram?> _loadShader() async {
    try {
      final program = await FragmentProgram.fromAsset(
        'shaders/liquid_glass_ambient.frag',
      );
      _program = program;
      return program;
    } on Object {
      return null;
    }
  }
}

/// Theme-aware ambient background with luminous radial illumination, smooth
/// curved translucent bottom layers, crisp arc hairlines, and anti-banding dithering.
class LiquidGlassBackground extends StatefulWidget {
  const LiquidGlassBackground({
    super.key,
    required this.child,
    this.variant = AmbientVariant.catalog,
  });

  final Widget child;
  final AmbientVariant variant;

  @override
  State<LiquidGlassBackground> createState() => _LiquidGlassBackgroundState();
}

class _LiquidGlassBackgroundState extends State<LiquidGlassBackground> {
  FragmentProgram? _program;

  @override
  void initState() {
    super.initState();
    _program = _AmbientShaderCache.program;
    if (_program == null) {
      _AmbientShaderCache.ensureLoaded().then((program) {
        if (mounted && program != null) {
          setState(() => _program = program);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = _AmbientPalette.resolve(dark, widget.variant);
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            isComplex: true,
            willChange: false,
            painter: _AmbientBackgroundPainter(
              dark: dark,
              palette: palette,
              program: _program,
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

@immutable
class _AmbientPalette {
  const _AmbientPalette({
    required this.baseTop,
    required this.baseBottom,
    required this.topGlow,
    required this.bottomGlow,
    required this.rightGlow,
    required this.waveFill,
    required this.upperArcStart,
    required this.upperArcEnd,
    required this.lowerArcColor,
  });

  final Color baseTop;
  final Color baseBottom;
  final Color topGlow;
  final Color bottomGlow;
  final Color rightGlow;
  final Color waveFill;
  final Color upperArcStart;
  final Color upperArcEnd;
  final Color lowerArcColor;

  static _AmbientPalette resolve(bool dark, AmbientVariant variant) {
    if (!dark) {
      return switch (variant) {
        AmbientVariant.years => const _AmbientPalette(
          baseTop: Color(0xFFF0F6FC),
          baseBottom: Color(0xFFBED8EC),
          topGlow: Color(0x9E8CC0EA),
          bottomGlow: Color(0x92A5D2AE),
          rightGlow: Color(0x66BBD8F0),
          waveFill: Color(0x52FFFFFF),
          upperArcStart: Color(0xF5FFFFFF),
          upperArcEnd: Color(0xA6FFFFFF),
          lowerArcColor: Color(0x70FFFFFF),
        ),
        AmbientVariant.error => const _AmbientPalette(
          baseTop: Color(0xFFF4F6FB),
          baseBottom: Color(0xFFCDDCEB),
          topGlow: Color(0x909AC3E6),
          bottomGlow: Color(0x8CE3B4B3),
          rightGlow: Color(0x5EC7DCF0),
          waveFill: Color(0x4EFFFFFF),
          upperArcStart: Color(0xF2FFFFFF),
          upperArcEnd: Color(0xA0FFFFFF),
          lowerArcColor: Color(0x68FFFFFF),
        ),
        AmbientVariant.admin => const _AmbientPalette(
          baseTop: Color(0xFFECF4FC),
          baseBottom: Color(0xFFB6D2EB),
          topGlow: Color(0xA485BAE6),
          bottomGlow: Color(0x8E9AC4E8),
          rightGlow: Color(0x6AB2D2EE),
          waveFill: Color(0x54FFFFFF),
          upperArcStart: Color(0xF5FFFFFF),
          upperArcEnd: Color(0xA8FFFFFF),
          lowerArcColor: Color(0x72FFFFFF),
        ),
        AmbientVariant.catalog => const _AmbientPalette(
          baseTop: Color(0xFFEDF5FC),
          baseBottom: Color(0xFFB8D6EE),
          topGlow: Color(0xA686BFE8),
          bottomGlow: Color(0x989AC7EC),
          rightGlow: Color(0x6EB4D4EE),
          waveFill: Color(0x56FFFFFF),
          upperArcStart: Color(0xF5FFFFFF),
          upperArcEnd: Color(0xA8FFFFFF),
          lowerArcColor: Color(0x72FFFFFF),
        ),
      };
    }
    return switch (variant) {
      AmbientVariant.years => const _AmbientPalette(
        baseTop: Color(0xFF050D1A),
        baseBottom: Color(0xFF06101B),
        topGlow: Color(0x9E1E6796),
        bottomGlow: Color(0x9231552B),
        rightGlow: Color(0x550C3258),
        waveFill: Color(0x1C38602F),
        upperArcStart: Color(0x5C9EC9B0),
        upperArcEnd: Color(0x388ABAE0),
        lowerArcColor: Color(0x229FC6B2),
      ),
      AmbientVariant.error => const _AmbientPalette(
        baseTop: Color(0xFF050C18),
        baseBottom: Color(0xFF0B0A10),
        topGlow: Color(0x941E638F),
        bottomGlow: Color(0x8F5E1513),
        rightGlow: Color(0x440D2A4A),
        waveFill: Color(0x1E4A0B0A),
        upperArcStart: Color(0x52C99A99),
        upperArcEnd: Color(0x368BBCE0),
        lowerArcColor: Color(0x20BA8A88),
      ),
      AmbientVariant.admin => const _AmbientPalette(
        baseTop: Color(0xFF050C18),
        baseBottom: Color(0xFF061322),
        topGlow: Color(0xA6216EA1),
        bottomGlow: Color(0x6E144975),
        rightGlow: Color(0x500C2D54),
        waveFill: Color(0x1B216EA1),
        upperArcStart: Color(0x529ACAF0),
        upperArcEnd: Color(0x3482B2D8),
        lowerArcColor: Color(0x228AC0E8),
      ),
      AmbientVariant.catalog => const _AmbientPalette(
        baseTop: Color(0xFF050D1A),
        baseBottom: Color(0xFF061526),
        topGlow: Color(0xA6216EA1),
        bottomGlow: Color(0x82174D7A),
        rightGlow: Color(0x550C355D),
        waveFill: Color(0x1C216EA1),
        upperArcStart: Color(0x56A5D2F5),
        upperArcEnd: Color(0x3486B7DC),
        lowerArcColor: Color(0x2295C5EA),
      ),
    };
  }
}

class _AmbientBackgroundPainter extends CustomPainter {
  _AmbientBackgroundPainter({
    required this.dark,
    required this.palette,
    required this.program,
  });

  final bool dark;
  final _AmbientPalette palette;
  final FragmentProgram? program;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    final shaderProgram = program;
    if (shaderProgram != null) {
      final shader = shaderProgram.fragmentShader();
      var i = 0;
      shader.setFloat(i++, size.width);
      shader.setFloat(i++, size.height);
      shader.setFloat(i++, dark ? 1.0 : 0.0);
      i = _writeColor(shader, i, palette.baseTop);
      i = _writeColor(shader, i, palette.baseBottom);
      i = _writeColor(shader, i, palette.topGlow);
      i = _writeColor(shader, i, palette.bottomGlow);
      i = _writeColor(shader, i, palette.rightGlow);
      _writeColor(shader, i, palette.waveFill);
      canvas.drawRect(rect, Paint()..shader = shader);
    } else {
      _paintFallbackGradient(canvas, size, rect);
    }

    _paintCrispArcs(canvas, size);
  }

  int _writeColor(FragmentShader shader, int index, Color color) {
    shader.setFloat(index++, color.r);
    shader.setFloat(index++, color.g);
    shader.setFloat(index++, color.b);
    shader.setFloat(index++, color.a);
    return index;
  }

  void _paintFallbackGradient(Canvas canvas, Size size, Rect rect) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.baseTop, palette.baseBottom],
        ).createShader(rect),
    );

    if (!dark) {
      _paintRadial(
        canvas,
        size,
        const Alignment(-0.8, -0.84),
        0.95,
        Colors.white.withValues(alpha: 0.90),
      );
      _paintRadial(
        canvas,
        size,
        const Alignment(-0.35, -0.05),
        0.92,
        const Color(0xFFFBFDFE).withValues(alpha: 0.55),
      );
    }

    _paintRadial(
      canvas,
      size,
      const Alignment(0.88, -0.84),
      0.86,
      palette.topGlow,
    );
    _paintRadial(
      canvas,
      size,
      const Alignment(-0.62, 0.88),
      0.95,
      palette.bottomGlow,
    );
    _paintRadial(
      canvas,
      size,
      const Alignment(0.84, 0.16),
      0.72,
      palette.rightGlow,
    );

    final wave1 = Path()
      ..moveTo(0, size.height * 0.805)
      ..quadraticBezierTo(
        size.width * 0.50,
        size.height * 0.838,
        size.width,
        size.height * 0.962,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(wave1, Paint()..color = palette.waveFill);

    final wave2 = Path()
      ..moveTo(0, size.height * 0.868)
      ..quadraticBezierTo(
        size.width * 0.50,
        size.height * 0.902,
        size.width,
        size.height * 1.012,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      wave2,
      Paint()..color = palette.waveFill.withValues(alpha: palette.waveFill.a * 0.7),
    );
  }

  void _paintRadial(
    Canvas canvas,
    Size size,
    Alignment center,
    double radiusFactor,
    Color color,
  ) {
    final origin = center.alongSize(size);
    final radius = math.max(size.width, size.height) * radiusFactor;
    final rect = Rect.fromCircle(center: origin, radius: radius);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
          stops: const [0.0, 1.0],
        ).createShader(rect),
    );
  }

  void _paintCrispArcs(Canvas canvas, Size size) {
    final upperArc = Path()
      ..moveTo(-4, size.height * 0.805)
      ..quadraticBezierTo(
        size.width * 0.50,
        size.height * 0.838,
        size.width + 4,
        size.height * 0.962,
      );
    final arcRect = Rect.fromLTWH(
      0,
      size.height * 0.78,
      size.width,
      size.height * 0.22,
    );
    canvas.drawPath(
      upperArc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = dark ? 0.9 : 1.05
        ..isAntiAlias = true
        ..shader = LinearGradient(
          colors: [
            palette.upperArcStart,
            palette.upperArcStart.withValues(alpha: palette.upperArcStart.a * 0.82),
            palette.upperArcEnd,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(arcRect),
    );

    final lowerArc = Path()
      ..moveTo(-4, size.height * 0.868)
      ..quadraticBezierTo(
        size.width * 0.50,
        size.height * 0.902,
        size.width + 4,
        size.height * 1.012,
      );
    canvas.drawPath(
      lowerArc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..isAntiAlias = true
        ..color = palette.lowerArcColor,
    );
  }

  @override
  bool shouldRepaint(covariant _AmbientBackgroundPainter oldDelegate) =>
      oldDelegate.dark != dark ||
      oldDelegate.palette != palette ||
      oldDelegate.program != program;
}

/// Optical 7-layer 3D Liquid Glass surface. Never blurs or distorts [child].
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.variant = LiquidGlassVariant.card,
    this.borderRadius,
    this.radius = ExaRadii.card,
    this.padding,
    this.blurSigma,
    this.highlightAlignment,
    this.highlightOpacity = 0.0,
    this.customFillGradient,
    this.customBorderGradient,
    this.customShadows,
  });

  final Widget child;
  final LiquidGlassVariant variant;
  final BorderRadius? borderRadius;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final double? blurSigma;
  final Alignment? highlightAlignment;
  final double highlightOpacity;
  final Gradient? customFillGradient;
  final Gradient? customBorderGradient;
  final List<BoxShadow>? customShadows;

  @override
  Widget build(BuildContext context) {
    final material = LiquidGlassMaterial.resolve(
      context,
      variant,
      blurOverride: blurSigma,
    );
    final resolvedRadius = borderRadius ?? BorderRadius.circular(radius);
    final fill = customFillGradient ?? material.fillGradient;
    final border = customBorderGradient ?? material.borderGradient;
    final shadows = customShadows ?? material.shadows;

    Widget content = Stack(
      fit: StackFit.passthrough,
      children: [
        // Layer 3: translucent theme-aware gradient tint.
        Positioned.fill(
          child: DecoratedBox(decoration: BoxDecoration(gradient: fill)),
        ),
        // Layers 4–6: soft internal lighting, directional sheen, specular edge border.
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _LiquidGlassOpticalPainter(
                borderRadius: resolvedRadius,
                borderGradient: border,
                borderWidth: material.borderWidth,
                topSheenColor: material.topSheenColor,
                bottomRimColor: material.bottomRimColor,
                innerShadowColor: material.innerShadowColor,
                sheenHeightFraction: material.sheenHeightFraction,
                useTopGlossBand: material.useTopGlossBand,
                highlightAlignment: highlightAlignment,
                highlightOpacity: highlightOpacity,
              ),
            ),
          ),
        ),
        // Layer 7: sharp, undistorted child content.
        Padding(padding: padding ?? EdgeInsets.zero, child: child),
      ],
    );

    if (material.blurSigma > 0) {
      content = BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: material.blurSigma,
          sigmaY: material.blurSigma,
        ),
        child: content,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: resolvedRadius,
        boxShadow: shadows,
      ),
      child: ClipRRect(
        borderRadius: resolvedRadius,
        child: Material(type: MaterialType.transparency, child: content),
      ),
    );
  }
}

class _LiquidGlassOpticalPainter extends CustomPainter {
  const _LiquidGlassOpticalPainter({
    required this.borderRadius,
    required this.borderGradient,
    required this.borderWidth,
    required this.topSheenColor,
    required this.bottomRimColor,
    required this.innerShadowColor,
    required this.sheenHeightFraction,
    required this.useTopGlossBand,
    required this.highlightAlignment,
    required this.highlightOpacity,
  });

  final BorderRadius borderRadius;
  final Gradient borderGradient;
  final double borderWidth;
  final Color topSheenColor;
  final Color bottomRimColor;
  final Color innerShadowColor;
  final double sheenHeightFraction;
  final bool useTopGlossBand;
  final Alignment? highlightAlignment;
  final double highlightOpacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect);

    canvas.save();
    canvas.clipRRect(rrect);

    // Top directional reflection / glossy dome sheen.
    final sheenHeight = size.height * sheenHeightFraction;
    final sheenRect = Rect.fromLTWH(0, 0, size.width, sheenHeight);
    canvas.drawRect(
      sheenRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: useTopGlossBand
              ? [
                  topSheenColor,
                  topSheenColor.withValues(alpha: topSheenColor.a * 0.25),
                  topSheenColor.withValues(alpha: 0),
                ]
              : [topSheenColor, topSheenColor.withValues(alpha: 0)],
          stops: useTopGlossBand ? const [0.0, 0.55, 1.0] : const [0.0, 1.0],
        ).createShader(sheenRect),
    );

    // Subtle bottom inner caustic glow for glass thickness.
    final bottomHeight = math.min(size.height * 0.28, 18.0);
    final bottomRect = Rect.fromLTWH(
      0,
      size.height - bottomHeight,
      size.width,
      bottomHeight,
    );
    canvas.drawRect(
      bottomRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [bottomRimColor, bottomRimColor.withValues(alpha: 0)],
        ).createShader(bottomRect),
    );

    // Soft inner bevel highlight along top edge only (no hard double outline).
    final topHairlineHeight = math.min(size.height * 0.14, 3.0);
    final topHairlineRect = Rect.fromLTWH(0, 0, size.width, topHairlineHeight);
    canvas.drawRect(
      topHairlineRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            topSheenColor.withValues(alpha: topSheenColor.a * 0.65),
            topSheenColor.withValues(alpha: 0),
          ],
        ).createShader(topHairlineRect),
    );

    // Interactive press highlight reacting to touch location.
    if (highlightOpacity > 0.001 && highlightAlignment != null) {
      final origin = highlightAlignment!.alongSize(size);
      final radius = math.max(size.width, size.height) * 0.65;
      final glowRect = Rect.fromCircle(center: origin, radius: radius);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: highlightOpacity * 0.22),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(glowRect),
      );
    }

    canvas.restore();

    // Continuous thin specular border stroke on the exact outer silhouette.
    final strokeRect = rect.deflate(borderWidth * 0.5);
    final strokeRRect = borderRadius.toRRect(strokeRect);
    canvas.drawRRect(
      strokeRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..isAntiAlias = true
        ..shader = borderGradient.createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassOpticalPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.borderGradient != borderGradient ||
      oldDelegate.borderWidth != borderWidth ||
      oldDelegate.topSheenColor != topSheenColor ||
      oldDelegate.bottomRimColor != bottomRimColor ||
      oldDelegate.innerShadowColor != innerShadowColor ||
      oldDelegate.sheenHeightFraction != sheenHeightFraction ||
      oldDelegate.useTopGlossBand != useTopGlossBand ||
      oldDelegate.highlightAlignment != highlightAlignment ||
      oldDelegate.highlightOpacity != highlightOpacity;
}

/// Interactive wrapper that gives glass controls tactile press scaling and
/// subtle pointer-tracked specular feedback while respecting reduced motion.
class _GlassPressable extends StatefulWidget {
  const _GlassPressable({
    required this.onTap,
    required this.builder,
    this.scaleDown = 0.978,
    this.enabled = true,
  });

  final VoidCallback? onTap;
  final Widget Function(
    BuildContext context,
    Alignment? highlightAlignment,
    double highlightOpacity,
  )
  builder;
  final double scaleDown;
  final bool enabled;

  @override
  State<_GlassPressable> createState() => _GlassPressableState();
}

class _GlassPressableState extends State<_GlassPressable> {
  bool _pressed = false;
  Alignment? _alignment;

  void _updateAlignment(Offset localPosition, Size size) {
    if (size.isEmpty) return;
    final x = (localPosition.dx / size.width * 2) - 1;
    final y = (localPosition.dy / size.height * 2) - 1;
    _alignment = Alignment(x.clamp(-1.0, 1.0), y.clamp(-1.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: active
          ? (details) {
              final box = context.findRenderObject() as RenderBox?;
              if (box != null) _updateAlignment(details.localPosition, box.size);
              setState(() => _pressed = true);
            }
          : null,
      onTapUp: active ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: active ? () => setState(() => _pressed = false) : null,
      onTap: active ? widget.onTap : null,
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? widget.scaleDown : 1.0,
        duration: ExaDurations.press,
        curve: Curves.easeOutCubic,
        child: widget.builder(
          context,
          _alignment ?? Alignment.topCenter,
          _pressed ? 1.0 : 0.0,
        ),
      ),
    );
  }
}

/// Interactive Liquid Glass row card with tactile feedback and clean elevation.
class LiquidGlassCard extends StatelessWidget {
  const LiquidGlassCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsetsDirectional.fromSTEB(14, 13, 14, 13),
    this.radius = ExaRadii.card,
    this.minHeight = 76,
    this.semanticsLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double minHeight;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final card = _GlassPressable(
      onTap: onTap,
      scaleDown: 0.985,
      builder: (context, alignment, highlight) => LiquidGlassSurface(
        variant: LiquidGlassVariant.card,
        radius: radius,
        highlightAlignment: alignment,
        highlightOpacity: highlight,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    if (onTap == null) return card;
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: card,
    );
  }
}

/// Glossy 3D rounded square icon tile used for year codes, monograms, PDF, and theme icons.
class LiquidGlassIconTile extends StatelessWidget {
  const LiquidGlassIconTile({
    super.key,
    required this.topColor,
    required this.bottomColor,
    this.label,
    this.icon,
    this.size = 48,
    this.radius = ExaRadii.tile,
    this.labelSize,
  }) : assert(label != null || icon != null);

  const LiquidGlassIconTile.navy({
    super.key,
    this.label,
    this.icon,
    this.size = 48,
    this.radius = ExaRadii.tile,
    this.labelSize,
  }) : topColor = const Color(0xFF1A3A8C),
       bottomColor = const Color(0xFF010B33);

  const LiquidGlassIconTile.slate({
    super.key,
    this.label,
    this.icon,
    this.size = 48,
    this.radius = ExaRadii.tile,
    this.labelSize,
  }) : topColor = const Color(0xFF536EA3),
       bottomColor = const Color(0xFF283D6D);

  const LiquidGlassIconTile.forest({
    super.key,
    this.label,
    this.icon,
    this.size = 48,
    this.radius = ExaRadii.tile,
    this.labelSize,
  }) : topColor = const Color(0xFF5B8A50),
       bottomColor = const Color(0xFF305328);

  const LiquidGlassIconTile.burgundy({
    super.key,
    this.label,
    this.icon,
    this.size = 48,
    this.radius = ExaRadii.tile,
    this.labelSize,
  }) : topColor = const Color(0xFF6E1A18),
       bottomColor = const Color(0xFF2D0302);

  final Color topColor;
  final Color bottomColor;
  final String? label;
  final IconData? icon;
  final double size;
  final double radius;
  final double? labelSize;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final resolvedRadius = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: resolvedRadius,
        boxShadow: [
          BoxShadow(
            color: bottomColor.withValues(alpha: dark ? 0.45 : 0.28),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: resolvedRadius,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [topColor, bottomColor],
                  ),
                ),
              ),
              CustomPaint(
                painter: _IconTileGlossPainter(borderRadius: resolvedRadius),
              ),
              Center(
                child: label != null
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: Text(
                            label!,
                            maxLines: 1,
                            style: ExaTypography.tileCode(
                              size: labelSize ?? (label!.length >= 3 ? 13.5 : 16),
                            ),
                          ),
                        ),
                      )
                    : Icon(icon, size: size * 0.44, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconTileGlossPainter extends CustomPainter {
  const _IconTileGlossPainter({required this.borderRadius});
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect);
    canvas.save();
    canvas.clipRRect(rrect);
    final topBand = Rect.fromLTWH(0, 0, size.width, size.height * 0.48);
    canvas.drawRect(
      topBand,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(topBand),
    );
    canvas.restore();

    final strokeRect = rect.deflate(0.45);
    canvas.drawRRect(
      borderRadius.toRRect(strokeRect),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.34),
            Colors.white.withValues(alpha: 0.08),
            Colors.black.withValues(alpha: 0.24),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _IconTileGlossPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius;
}

enum LiquidGlassButtonStyle { primary, secondary, destructive }

/// Full-pill 3D Liquid Glass button matching all reference action buttons.
class LiquidGlassButton extends StatelessWidget {
  const LiquidGlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = LiquidGlassButtonStyle.primary,
    this.icon,
    this.loading = false,
    this.height = 50,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final LiquidGlassButtonStyle style;
  final IconData? icon;
  final bool loading;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onPressed != null && !loading;
    final variant = switch (style) {
      LiquidGlassButtonStyle.primary => LiquidGlassVariant.pillPrimary,
      LiquidGlassButtonStyle.secondary => LiquidGlassVariant.pillSecondary,
      LiquidGlassButtonStyle.destructive => LiquidGlassVariant.pillDestructive,
    };
    final fg = switch (style) {
      LiquidGlassButtonStyle.primary ||
      LiquidGlassButtonStyle.destructive => Colors.white,
      LiquidGlassButtonStyle.secondary =>
        dark ? ExaColors.darkTextPrimary : ExaColors.lightTextPrimary,
    };

    final button = Opacity(
      opacity: enabled || loading ? 1.0 : 0.52,
      child: _GlassPressable(
        enabled: enabled,
        onTap: onPressed,
        scaleDown: 0.972,
        builder: (context, alignment, highlight) => LiquidGlassSurface(
          variant: variant,
          radius: ExaRadii.pill,
          highlightAlignment: alignment,
          highlightOpacity: highlight,
          child: SizedBox(
            height: height,
            width: expand ? double.infinity : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Center(
                child: loading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: fg,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (icon != null) ...[
                            Icon(icon, size: 18, color: fg),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ExaTypography.button(fg),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: button,
    );
  }
}

/// Circular Liquid Glass icon button (42dp visual orb inside 48×48dp target).
class LiquidGlassIconButton extends StatelessWidget {
  const LiquidGlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.size = 42,
    this.iconSize = 20,
    this.foregroundColor,
    this.plain = false,
    this.iconChild,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final double size;
  final double iconSize;
  final Color? foregroundColor;
  final bool plain;
  final Widget? iconChild;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg =
        foregroundColor ??
        (dark ? ExaColors.darkTextPrimary : ExaColors.lightTextPrimary);
    final glyph = iconChild ?? Icon(icon, size: iconSize, color: fg);

    final inner = plain
        ? SizedBox(width: 48, height: 48, child: glyph)
        : SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: SizedBox(
                width: size,
                height: size,
                child: LiquidGlassSurface(
                  variant: LiquidGlassVariant.control,
                  radius: ExaRadii.pill,
                  child: Center(child: glyph),
                ),
              ),
            ),
          );

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        enabled: onPressed != null,
        child: _GlassPressable(
          enabled: onPressed != null,
          onTap: onPressed,
          scaleDown: 0.92,
          builder: (context, _, _) => inner,
        ),
      ),
    );
  }
}

/// Compact edge-to-edge Liquid Glass app bar with circular back/appearance orbs.
class LiquidGlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const LiquidGlassAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.actions = const [],
    this.onTitleTap,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final List<Widget> actions;
  final VoidCallback? onTitleTap;

  @override
  Size get preferredSize => Size.fromHeight(
    subtitle == null ? ExaSpacing.appBarHeight : ExaSpacing.appBarHeight + 8,
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;
    final canPop = Navigator.of(context).canPop();
    final showBack = leading == null && automaticallyImplyLeading && canPop;

    final resolvedLeading =
        leading ??
        (showBack
            ? LiquidGlassIconButton(
                icon: Directionality.of(context) == TextDirection.rtl
                    ? Icons.arrow_forward_rounded
                    : Icons.arrow_back_rounded,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: preferredSize.height,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              resolvedLeading != null ? 14 : ExaSpacing.screenHorizontal,
              4,
              actions.isNotEmpty ? 14 : ExaSpacing.screenHorizontal,
              2,
            ),
            child: Row(
              children: [
                if (resolvedLeading != null) ...[
                  resolvedLeading,
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTitleTap,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ExaTypography.appBarTitle(primaryInk),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 1),
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ExaTypography.appBarSubtitle(secondaryInk),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (actions.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  ...actions,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen scaffold combining the ambient background, app bar, and safe areas.
class LiquidGlassScaffold extends StatelessWidget {
  const LiquidGlassScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomBar,
    this.ambientVariant = AmbientVariant.catalog,
    this.resizeToAvoidBottomInset = true,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomBar;
  final AmbientVariant ambientVariant;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: LiquidGlassBackground(
        variant: ambientVariant,
        child: Column(
          children: [
            ?appBar,
            Expanded(
              child: SafeArea(
                top: appBar == null,
                bottom: bottomBar == null,
                child: bottomBar == null
                    ? body
                    : ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (bounds) => const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black,
                            Colors.black,
                            Colors.transparent,
                          ],
                          stops: [0.0, 0.94, 1.0],
                        ).createShader(bounds),
                        child: body,
                      ),
              ),
            ),
            if (bottomBar != null) SafeArea(top: false, child: bottomBar!),
          ],
        ),
      ),
    );
  }
}

/// Glass capsule segmented control with an animated glossy sliding indicator.
class LiquidGlassSegmentedControl<T> extends StatelessWidget {
  const LiquidGlassSegmentedControl({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.height = 46,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final selectedIndex = math.max(0, values.indexOf(selected));
    final count = values.length;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final alignmentX = count <= 1 ? 0.0 : -1.0 + (2.0 * selectedIndex / (count - 1));
    final unselectedColor = dark
        ? ExaColors.darkTextPrimary.withValues(alpha: 0.88)
        : ExaColors.lightTextPrimary.withValues(alpha: 0.90);

    return LiquidGlassSurface(
      variant: LiquidGlassVariant.control,
      radius: ExaRadii.pill,
      blurSigma: 12,
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final segmentWidth = count == 0
                ? constraints.maxWidth
                : constraints.maxWidth / count;
            return Stack(
              children: [
                if (count > 0)
                  AnimatedAlign(
                    alignment: AlignmentDirectional(alignmentX, 0),
                    duration: reduceMotion
                        ? Duration.zero
                        : ExaDurations.segment,
                    curve: Curves.easeOutQuart,
                    child: SizedBox(
                      width: segmentWidth,
                      height: height,
                      child: const LiquidGlassSurface(
                        variant: LiquidGlassVariant.pillPrimary,
                        radius: ExaRadii.pill,
                        child: SizedBox.expand(),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    for (final value in values)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: value == selected,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onChanged(value),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                child: AnimatedDefaultTextStyle(
                                  duration: reduceMotion
                                      ? Duration.zero
                                      : const Duration(milliseconds: 180),
                                  style: ExaTypography.button(
                                    value == selected
                                        ? Colors.white
                                        : unselectedColor,
                                  ),
                                  child: Text(
                                    label(value),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Recessed frosted Liquid Glass text field with compact external label.
class LiquidGlassTextField extends StatefulWidget {
  const LiquidGlassTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hintText,
    this.obscureText = false,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? hintText;
  final bool obscureText;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;

  @override
  State<LiquidGlassTextField> createState() => _LiquidGlassTextFieldState();
}

class _LiquidGlassTextFieldState extends State<LiquidGlassTextField> {
  final _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted) setState(() => _focused = _focusNode.hasFocus);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final labelColor = dark
        ? ExaColors.darkSectionLabel
        : ExaColors.lightSectionLabel;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;

    final borderGradient = hasError
        ? LinearGradient(
            colors: [
              const Color(0xFFD96D6A).withValues(alpha: 0.78),
              const Color(0xFF8C2D2B).withValues(alpha: 0.65),
            ],
          )
        : _focused
        ? LinearGradient(
            colors: dark
                ? [
                    const Color(0xFF88C8FA).withValues(alpha: 0.72),
                    const Color(0xFF2E6FAA).withValues(alpha: 0.45),
                  ]
                : [
                    ExaColors.blue.withValues(alpha: 0.68),
                    ExaColors.navy.withValues(alpha: 0.35),
                  ],
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 2, bottom: 7),
          child: Text(
            widget.label,
            style: ExaTypography.sectionLabel(labelColor),
          ),
        ),
        LiquidGlassSurface(
          variant: LiquidGlassVariant.field,
          radius: ExaRadii.field,
          customBorderGradient: borderGradient,
          child: SizedBox(
            height: 48,
            child: Center(
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                obscureText: widget.obscureText,
                keyboardType: widget.keyboardType,
                textInputAction: widget.textInputAction,
                onChanged: widget.onChanged,
                style: ExaTypography.body(primaryInk),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  hintText: widget.hintText,
                  hintStyle: ExaTypography.body(
                    secondaryInk.withValues(alpha: 0.7),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, top: 5),
            child: Text(
              widget.errorText!,
              style: ExaTypography.cardSubtitle(
                dark
                    ? ExaColors.darkDestructiveText
                    : ExaColors.lightDestructiveText,
              ),
            ),
          ),
      ],
    );
  }
}

/// Frosted Liquid Glass dropdown selector backed by a glass popup menu.
class LiquidGlassDropdown<T> extends StatelessWidget {
  const LiquidGlassDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.itemLabel,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> items;
  final String Function(T) itemLabel;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = dark
        ? ExaColors.darkSectionLabel
        : ExaColors.lightSectionLabel;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 2, bottom: 7),
          child: Text(label, style: ExaTypography.sectionLabel(labelColor)),
        ),
        Builder(
          builder: (anchorContext) => _GlassPressable(
            onTap: items.isEmpty
                ? null
                : () async {
                    final selected = await showLiquidGlassPopupMenu<T>(
                      context: anchorContext,
                      items: [
                        for (final item in items)
                          LiquidGlassMenuItem<T>(
                            value: item,
                            label: itemLabel(item),
                            selected: item == value,
                          ),
                      ],
                    );
                    if (selected != null) onChanged(selected);
                  },
            scaleDown: 0.985,
            builder: (context, alignment, highlight) => LiquidGlassSurface(
              variant: LiquidGlassVariant.field,
              radius: ExaRadii.field,
              highlightAlignment: alignment,
              highlightOpacity: highlight,
              child: SizedBox(
                height: 48,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 10, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          itemLabel(value),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ExaTypography.body(primaryInk),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: secondaryInk,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Entry descriptor for [showLiquidGlassPopupMenu].
class LiquidGlassMenuItem<T> {
  const LiquidGlassMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.destructive = false,
    this.selected = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final bool destructive;
  final bool selected;
}

/// Shows an anchored frosted Liquid Glass popup menu replacing Material menus.
Future<T?> showLiquidGlassPopupMenu<T>({
  required BuildContext context,
  required List<LiquidGlassMenuItem<T>> items,
}) {
  final box = context.findRenderObject() as RenderBox?;
  final overlay =
      Navigator.of(context).overlay?.context.findRenderObject() as RenderBox?;
  final targetTopLeft = box != null && overlay != null
      ? box.localToGlobal(Offset.zero, ancestor: overlay)
      : const Offset(20, 100);
  final targetSize = box?.size ?? const Size(160, 48);
  final overlaySize = overlay?.size ?? MediaQuery.sizeOf(context);
  final isRtl = Directionality.of(context) == TextDirection.rtl;

  const menuMinWidth = 176.0;
  final menuWidth = math.min(
    overlaySize.width - 28,
    math.max(menuMinWidth, targetSize.width),
  );
  final estimatedHeight = items.length * 46.0 + 12.0;

  double left;
  if (isRtl) {
    left = targetTopLeft.dx;
  } else {
    left = targetTopLeft.dx + targetSize.width - menuWidth;
  }
  left = left.clamp(14.0, overlaySize.width - menuWidth - 14.0);

  var top = targetTopLeft.dy + targetSize.height + 6;
  if (top + estimatedHeight > overlaySize.height - 20) {
    top = math.max(20.0, targetTopLeft.dy - estimatedHeight - 6);
  }

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.14),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      final dark = Theme.of(dialogContext).brightness == Brightness.dark;
      final primaryInk = dark
          ? ExaColors.darkTextPrimary
          : ExaColors.lightTextPrimary;
      final destructiveInk = dark
          ? ExaColors.darkDestructiveText
          : ExaColors.lightDestructiveText;
      return Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: menuWidth,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: overlaySize.height * 0.55),
              child: LiquidGlassSurface(
                variant: LiquidGlassVariant.control,
                radius: ExaRadii.menu,
                blurSigma: 20,
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final item in items)
                        Semantics(
                          button: true,
                          selected: item.selected,
                          child: InkWell(
                            onTap: () => Navigator.of(dialogContext).pop(item.value),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 44),
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                14,
                                8,
                                14,
                                8,
                              ),
                              color: item.selected
                                  ? (dark ? ExaColors.blue : ExaColors.navy)
                                        .withValues(alpha: dark ? 0.24 : 0.08)
                                  : Colors.transparent,
                              child: Row(
                                children: [
                                  if (item.icon != null) ...[
                                    Icon(
                                      item.icon,
                                      size: 18,
                                      color: item.destructive
                                          ? destructiveInk
                                          : primaryInk,
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  Expanded(
                                    child: Text(
                                      item.label,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: ExaTypography.body(
                                        item.destructive
                                            ? destructiveInk
                                            : primaryInk,
                                      ).copyWith(
                                        fontWeight: item.selected
                                            ? FontWeight.w500
                                            : FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                  if (item.selected) ...[
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.check_rounded,
                                      size: 17,
                                      color: dark
                                          ? ExaColors.blueSoft
                                          : ExaColors.navy,
                                    ),
                                  ],
                                ],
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
        ],
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          alignment: Alignment.topCenter,
          child: child,
        ),
      );
    },
  );
}

/// Liquid Glass bottom sheet matching the reference delete-confirmation sheet.
class LiquidGlassBottomSheet extends StatelessWidget {
  const LiquidGlassBottomSheet({
    super.key,
    required this.title,
    this.message,
    this.body,
    required this.actions,
    this.destructiveTint = false,
  });

  final String title;
  final String? message;
  final Widget? body;
  final List<Widget> actions;
  final bool destructiveTint;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;
    final handleColor = dark
        ? Colors.white.withValues(alpha: 0.62)
        : const Color(0xFF53657B).withValues(alpha: 0.72);
    final fillGradient = destructiveTint && dark
        ? LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              const Color(0xFF0E1D31).withValues(alpha: 0.74),
              const Color(0xFF0A121F).withValues(alpha: 0.80),
              const Color(0xFF280B0C).withValues(alpha: 0.76),
            ],
          )
        : null;

    return LiquidGlassSurface(
      variant: LiquidGlassVariant.sheet,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(ExaRadii.sheet),
      ),
      blurSigma: 22,
      customFillGradient: fillGradient,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: handleColor,
                    borderRadius: BorderRadius.circular(ExaRadii.pill),
                  ),
                ),
              ),
              const SizedBox(height: 26),
              Text(
                title,
                style: ExaTypography.appBarTitle(primaryInk).copyWith(
                  fontSize: 18.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: 10),
                Text(message!, style: ExaTypography.body(secondaryInk)),
              ],
              if (body != null) ...[const SizedBox(height: 14), body!],
              const SizedBox(height: 46),
              for (var i = 0; i < actions.length; i++) ...[
                actions[i],
                if (i != actions.length - 1) const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Presents a [LiquidGlassBottomSheet] with smooth spring-like motion.
Future<T?> showLiquidGlassBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    elevation: 0,
    isScrollControlled: true,
    barrierColor: Colors.black.withValues(alpha: dark ? 0.34 : 0.14),
    sheetAnimationStyle: reduceMotion
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: ExaDurations.sheet,
            reverseDuration: Duration(milliseconds: 220),
          ),
    builder: builder,
  );
}

/// Centered Liquid Glass dialog for compact alerts and confirmations.
class LiquidGlassDialog extends StatelessWidget {
  const LiquidGlassDialog({
    super.key,
    required this.title,
    this.message,
    this.content,
    required this.actions,
  });

  final String title;
  final String? message;
  final Widget? content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: LiquidGlassSurface(
          variant: LiquidGlassVariant.dialog,
          radius: ExaRadii.dialog,
          blurSigma: 22,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: ExaTypography.appBarTitle(primaryInk)),
              if (message != null) ...[
                const SizedBox(height: 8),
                Text(message!, style: ExaTypography.body(secondaryInk)),
              ],
              if (content != null) ...[const SizedBox(height: 14), content!],
              const SizedBox(height: 20),
              for (var i = 0; i < actions.length; i++) ...[
                actions[i],
                if (i != actions.length - 1) const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<T?> showLiquidGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: true,
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  barrierColor: Colors.black.withValues(alpha: 0.28),
  transitionDuration: const Duration(milliseconds: 220),
  pageBuilder: (dialogContext, _, _) => builder(dialogContext),
  transitionBuilder: (context, animation, _, child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
        child: child,
      ),
    );
  },
);

/// Floating Liquid Glass snackbar replacing default Material snackbars.
void showLiquidGlassSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final dark = Theme.of(context).brightness == Brightness.dark;
  final fg = isError
      ? (dark ? ExaColors.darkDestructiveText : ExaColors.lightDestructiveText)
      : (dark ? ExaColors.darkTextPrimary : ExaColors.lightTextPrimary);

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        padding: EdgeInsets.zero,
        duration: const Duration(seconds: 3),
        content: LiquidGlassSurface(
          variant: LiquidGlassVariant.control,
          radius: ExaRadii.card,
          blurSigma: 18,
          customBorderGradient: isError
              ? LinearGradient(
                  colors: [
                    const Color(0xFFD96D6A).withValues(alpha: 0.65),
                    const Color(0xFF8C2D2B).withValues(alpha: 0.45),
                  ],
                )
              : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                size: 18,
                color: fg,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: ExaTypography.body(fg).copyWith(fontSize: 13.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
}

/// Sleek linear progress readout matching reference screen 18 (Download progress).
class GlassProgressIndicator extends StatelessWidget {
  const GlassProgressIndicator({
    super.key,
    required this.label,
    required this.progress,
  });

  final String label;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;
    final fillColor = dark ? ExaColors.blueSoft : ExaColors.navy;
    final trackColor = dark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0x22011047);
    final percentText = progress == null
        ? '—'
        : '${(progress!.clamp(0.0, 1.0) * 100).round()}%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: ExaTypography.cardSubtitle(secondaryInk),
              ),
            ),
            Text(
              percentText,
              style: ExaTypography.cardSubtitle(secondaryInk).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(ExaRadii.pill),
          child: SizedBox(
            height: 4,
            child: LinearProgressIndicator(
              value: progress?.clamp(0.0, 1.0),
              backgroundColor: trackColor,
              valueColor: AlwaysStoppedAnimation<Color>(fillColor),
            ),
          ),
        ),
      ],
    );
  }
}

/// Calm glass skeleton cards with a GPU-friendly diagonal shimmer sweep.
class GlassSkeleton extends StatefulWidget {
  const GlassSkeleton({super.key, this.itemCount = 3, this.isGrid = false});
  final int itemCount;
  final bool isGrid;

  @override
  State<GlassSkeleton> createState() => _GlassSkeletonState();
}

class _GlassSkeletonState extends State<GlassSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ExaDurations.shimmer,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  BoxDecoration _boneDecoration({
    required double sweep,
    required Color baseColor,
    required Color midColor,
    required Color shineColor,
    required double radius,
  }) => BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    gradient: LinearGradient(
      begin: Alignment(sweep - 1.2, -0.25),
      end: Alignment(sweep + 1.2, 0.25),
      colors: [baseColor, midColor, shineColor, midColor, baseColor],
      stops: const [0.0, 0.34, 0.5, 0.66, 1.0],
    ),
  );

  Widget _shimmerCard({
    required double sweep,
    required Color baseColor,
    required Color midColor,
    required Color shineColor,
    required bool isGrid,
  }) => LiquidGlassSurface(
    variant: LiquidGlassVariant.card,
    radius: ExaRadii.card,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    child: isGrid
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: _boneDecoration(
                  sweep: sweep,
                  baseColor: baseColor,
                  midColor: midColor,
                  shineColor: shineColor,
                  radius: ExaRadii.tile,
                ),
              ),
              const SizedBox(height: 16),
              FractionallySizedBox(
                widthFactor: 0.84,
                child: Container(
                  height: 13,
                  decoration: _boneDecoration(
                    sweep: sweep,
                    baseColor: baseColor,
                    midColor: midColor,
                    shineColor: shineColor,
                    radius: 6.5,
                  ),
                ),
              ),
              const SizedBox(height: 9),
              FractionallySizedBox(
                widthFactor: 0.54,
                child: Container(
                  height: 10,
                  decoration: _boneDecoration(
                    sweep: sweep,
                    baseColor: baseColor,
                    midColor: midColor,
                    shineColor: shineColor,
                    radius: 5,
                  ),
                ),
              ),
            ],
          )
        : Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: _boneDecoration(
                  sweep: sweep,
                  baseColor: baseColor,
                  midColor: midColor,
                  shineColor: shineColor,
                  radius: ExaRadii.tile,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(
                      widthFactor: 0.68,
                      child: Container(
                        height: 12,
                        decoration: _boneDecoration(
                          sweep: sweep,
                          baseColor: baseColor,
                          midColor: midColor,
                          shineColor: shineColor,
                          radius: 6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FractionallySizedBox(
                      widthFactor: 0.44,
                      child: Container(
                        height: 10,
                        decoration: _boneDecoration(
                          sweep: sweep,
                          baseColor: baseColor,
                          midColor: midColor,
                          shineColor: shineColor,
                          radius: 5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = dark
        ? const Color(0xFF1A314D)
        : const Color(0xFFD2E2F0);
    final midColor = dark
        ? const Color(0xFF28466B)
        : const Color(0xFFE7F0F9);
    final shineColor = dark
        ? const Color(0xFF426E9F)
        : const Color(0xFFFFFFFF);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final sweep = Curves.easeInOutSine.transform(_controller.value) * 3.0 - 1.5;
          if (widget.isGrid) {
            final rows = (widget.itemCount / 2).ceil();
            return ListView.separated(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                ExaSpacing.screenHorizontal,
                14,
                ExaSpacing.screenHorizontal,
                24,
              ),
              itemCount: rows,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: ExaSpacing.cardGap),
              itemBuilder: (context, rowIndex) {
                final first = rowIndex * 2;
                final second = first + 1;
                return Row(
                  children: [
                    Expanded(
                      child: _shimmerCard(
                        sweep: sweep - rowIndex * 0.22,
                        baseColor: baseColor,
                        midColor: midColor,
                        shineColor: shineColor,
                        isGrid: true,
                      ),
                    ),
                    const SizedBox(width: ExaSpacing.cardGap),
                    Expanded(
                      child: second < widget.itemCount
                          ? _shimmerCard(
                              sweep: sweep - (rowIndex * 0.22 + 0.12),
                              baseColor: baseColor,
                              midColor: midColor,
                              shineColor: shineColor,
                              isGrid: true,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                );
              },
            );
          }
          return ListView.separated(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              ExaSpacing.screenHorizontal,
              16,
              ExaSpacing.screenHorizontal,
              24,
            ),
            itemCount: widget.itemCount,
            separatorBuilder: (_, _) =>
                const SizedBox(height: ExaSpacing.cardGap),
            itemBuilder: (context, index) => _shimmerCard(
              sweep: sweep - index * 0.18,
              baseColor: baseColor,
              midColor: midColor,
              shineColor: shineColor,
              isGrid: false,
            ),
          );
        },
      ),
    );
  }
}

/// Minimal left-aligned empty state matching reference screen 15.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Text(
        message,
        style: ExaTypography.body(
          dark ? ExaColors.darkTextPrimary : ExaColors.lightTextPrimary,
        ),
      ),
    );
  }
}

/// Minimal left-aligned error state matching reference screens 17 and 20.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.title,
    this.message,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String title;
  final String? message;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ExaSpacing.screenHorizontal,
        40,
        ExaSpacing.screenHorizontal,
        24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: ExaTypography.cardTitle(primaryInk).copyWith(fontSize: 15.5),
          ),
          if (message != null) ...[
            const SizedBox(height: 10),
            Text(
              message!,
              style: ExaTypography.cardSubtitle(secondaryInk).copyWith(
                fontSize: 13.5,
              ),
            ),
          ],
          if (primaryLabel != null && onPrimary != null) ...[
            const SizedBox(height: 22),
            LiquidGlassButton(
              label: primaryLabel!,
              onPressed: onPrimary,
              style: LiquidGlassButtonStyle.primary,
            ),
          ],
          if (secondaryLabel != null && onSecondary != null) ...[
            const SizedBox(height: 10),
            LiquidGlassButton(
              label: secondaryLabel!,
              onPressed: onSecondary,
              style: LiquidGlassButtonStyle.secondary,
            ),
          ],
        ],
      ),
    );
  }
}

/// Small circular theme-toggle glass button displaying moon (light) or sun (dark).
class AppearanceIconButton extends StatelessWidget {
  const AppearanceIconButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return LiquidGlassIconButton(
      icon: dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      iconSize: 19,
      tooltip: 'Appearance',
      onPressed: onPressed,
    );
  }
}

/// Crisp radio indicator circle matching reference screen 19 (Appearance).
class LiquidGlassRadio extends StatelessWidget {
  const LiquidGlassRadio({super.key, required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final strokeColor = dark
        ? Colors.white.withValues(alpha: 0.72)
        : const Color(0xFF334763);
    final activeFill = dark ? Colors.white : ExaColors.navy;

    return AnimatedContainer(
      duration: ExaDurations.state,
      curve: Curves.easeOutCubic,
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? activeFill : Colors.transparent,
        border: Border.all(
          color: selected ? activeFill : strokeColor,
          width: 1.25,
        ),
      ),
    );
  }
}

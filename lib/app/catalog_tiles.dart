import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'liquid_glass.dart';
import 'theme.dart';

/// Reveals catalog rows with a short staggered fade and lift.
class GlassEntrance extends StatefulWidget {
  const GlassEntrance({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<GlassEntrance> createState() => _GlassEntranceState();
}

class _GlassEntranceState extends State<GlassEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.06),
    end: Offset.zero,
  ).animate(_opacity);
  Timer? _delay;
  bool _started = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      final delayMs = widget.index.clamp(0, 5) * 32;
      if (delayMs == 0) {
        _controller.forward();
      } else {
        _delay = Timer(Duration(milliseconds: delayMs), () {
          if (mounted) _controller.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _opacity,
        child: SlideTransition(position: _slide, child: widget.child),
      ),
    );
  }
}

/// Vertical card for 2-column grids on the home and faculties pages.
class AcademicGridTile extends StatelessWidget {
  const AcademicGridTile({
    super.key,
    required this.code,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.tileTopColor,
    required this.tileBottomColor,
  });

  final String code;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color tileTopColor;
  final Color tileBottomColor;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;

    return LiquidGlassCard(
      onTap: onTap,
      semanticsLabel: '$title, $subtitle',
      padding: const EdgeInsetsDirectional.fromSTEB(14, 16, 14, 14),
      minHeight: 132,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          LiquidGlassIconTile(
            label: code,
            topColor: tileTopColor,
            bottomColor: tileBottomColor,
            size: 46,
            radius: ExaRadii.tile,
          ),
          const SizedBox(height: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ExaTypography.cardTitle(primaryInk),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ExaTypography.cardSubtitle(secondaryInk),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Academic selection row card matching the reference L1/L2/L3 cards.
class AcademicYearTile extends StatelessWidget {
  const AcademicYearTile({
    super.key,
    required this.code,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.tileTopColor,
    required this.tileBottomColor,
  });

  factory AcademicYearTile.forYear({
    Key? key,
    required String id,
    required String name,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final normalized = id.toLowerCase();
    final (top, bottom) = switch (normalized) {
      'l1' => (const Color(0xFF1A3A8C), const Color(0xFF010B33)),
      'l2' => (const Color(0xFF5B8A50), const Color(0xFF305328)),
      'l3' => (const Color(0xFF6E1A18), const Color(0xFF2D0302)),
      'm1' => (const Color(0xFF4A68A3), const Color(0xFF233968)),
      'm2' => (const Color(0xFF264978), const Color(0xFF0C1E44)),
      _ => (const Color(0xFF1A3A8C), const Color(0xFF010B33)),
    };
    return AcademicYearTile(
      key: key,
      code: name.length <= 4 ? name.toUpperCase() : id.toUpperCase(),
      title: titleForYearId(id, name),
      subtitle: subtitle,
      onTap: onTap,
      tileTopColor: top,
      tileBottomColor: bottom,
    );
  }

  static String titleForYearId(String id, String fallback) =>
      switch (id.toLowerCase()) {
        'l1' => 'First year',
        'l2' => 'Second year',
        'l3' => 'Third year',
        'm1' => 'Master 1',
        'm2' => 'Master 2',
        _ => fallback,
      };

  final String code;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color tileTopColor;
  final Color tileBottomColor;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;

    return LiquidGlassCard(
      onTap: onTap,
      semanticsLabel: '$title, $subtitle',
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 14),
      minHeight: 78,
      child: Row(
        children: [
          LiquidGlassIconTile(
            label: code,
            topColor: tileTopColor,
            bottomColor: tileBottomColor,
            size: 48,
            radius: ExaRadii.tile,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ExaTypography.cardTitle(primaryInk),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ExaTypography.cardSubtitle(secondaryInk),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

/// Module selection card matching the reference AA semester cards.
class AcademicModuleTile extends StatelessWidget {
  const AcademicModuleTile({
    super.key,
    required this.code,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.alternateTone = false,
  });

  final String code;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool alternateTone;

  /// Generates a clean two-letter monogram from a module title.
  static String monogramFor(String name) {
    final words = name
        .split(RegExp(r'[\s\-_/]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'MD';
    if (words.length == 1) {
      return words.first
          .substring(0, words.first.length.clamp(1, 2))
          .toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;

    return LiquidGlassCard(
      onTap: onTap,
      semanticsLabel: '$title, $subtitle',
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 14),
      minHeight: 78,
      child: Row(
        children: [
          alternateTone
              ? LiquidGlassIconTile.slate(label: code, size: 48)
              : LiquidGlassIconTile.navy(label: code, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ExaTypography.cardTitle(primaryInk),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ExaTypography.cardSubtitle(secondaryInk),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// PDF document row card matching reference module & admin material cards.
class DocumentTile extends StatelessWidget {
  const DocumentTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isSolution = false,
    this.hasSolution = false,
    this.isCached = false,
    this.trailing,
    this.progress,
    this.onRemoveSaved,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isSolution;
  final bool hasSolution;
  final bool isCached;
  final Widget? trailing;
  final double? progress;
  final VoidCallback? onRemoveSaved;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primaryInk = dark
        ? ExaColors.darkTextPrimary
        : ExaColors.lightTextPrimary;
    final secondaryInk = dark
        ? ExaColors.darkTextSecondary
        : ExaColors.lightTextSecondary;
    final solutionColor = dark ? const Color(0xFF7CB472) : ExaColors.forest;

    final semantics = [
      title,
      subtitle,
      if (hasSolution) 'includes solution',
      if (isCached) 'saved offline',
    ].join(', ');

    return LiquidGlassCard(
      onTap: onTap,
      semanticsLabel: semantics,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 13, 12, 13),
      minHeight: 76,
      child: Row(
        children: [
          isSolution
              ? const LiquidGlassIconTile.forest(label: 'PDF', labelSize: 13.5)
              : const LiquidGlassIconTile.burgundy(
                  label: 'PDF',
                  labelSize: 13.5,
                ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ExaTypography.cardTitle(primaryInk),
                ),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    style: ExaTypography.cardSubtitle(secondaryInk),
                    children: [
                      TextSpan(text: subtitle),
                      if (hasSolution) ...[
                        const TextSpan(text: ' · '),
                        TextSpan(
                          text: 'Solution',
                          style: TextStyle(
                            color: solutionColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutBack,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) =>
                MediaQuery.disableAnimationsOf(context)
                ? child
                : FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.72,
                        end: 1.0,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
            child: progress != null
                ? SizedBox(
                    key: const ValueKey('progress'),
                    width: 48,
                    child: GlassProgressIndicator(
                      label: '',
                      progress: progress,
                    ),
                  )
                : onRemoveSaved != null
                ? IconButton(
                    key: const ValueKey('remove'),
                    tooltip: 'Remove saved files',
                    onPressed: onRemoveSaved,
                    icon: const Icon(Icons.delete_outline_rounded),
                  )
                : KeyedSubtree(
                    key: ValueKey('status:$isCached'),
                    child:
                        trailing ??
                        Icon(
                          isCached
                              ? Icons.check_circle_outline_rounded
                              : Icons.arrow_downward_rounded,
                          size: 20,
                          color: isCached ? solutionColor : primaryInk,
                        ),
                  ),
          ),
        ],
      ),
    );
  }
}

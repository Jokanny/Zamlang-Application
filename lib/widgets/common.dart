import 'package:flutter/material.dart';

import '../api.dart';
import '../state.dart';
import '../theme.dart';

/// Keeps content at a readable width on tablets and desktop browsers.
class PageWidth extends StatelessWidget {
  const PageWidth({super.key, required this.child, this.maxWidth = 720});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

/// A full-width scrolling page whose content is centred at a readable width.
///
/// The scroll view spans the whole screen (not just the centred column), so
/// the mouse wheel and drags scroll the page from anywhere, including the
/// empty margins on a wide browser window.
class ScrollPage extends StatelessWidget {
  const ScrollPage({
    super.key,
    required this.children,
    this.maxWidth = 720,
    this.padding = const EdgeInsets.all(20),
    this.centerVertically = false,
    this.physics,
  });

  final List<Widget> children;
  final ScrollPhysics? physics;
  final double maxWidth;
  final EdgeInsets padding;

  /// Centre short content vertically (e.g. a login form); it still scrolls
  /// when it doesn't fit.
  final bool centerVertically;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final side = ((box.maxWidth - maxWidth) / 2).clamp(0.0, double.infinity);
        final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
        return SingleChildScrollView(
          physics: physics,
          padding: padding.add(EdgeInsets.symmetric(horizontal: side)),
          child: centerVertically
              ? ConstrainedBox(
                  constraints: BoxConstraints(minHeight: (box.maxHeight - padding.vertical).clamp(0.0, double.infinity)),
                  child: Center(child: content),
                )
              : content,
        );
      });
}

// ---- backgrounds ----------------------------------------------------------

/// Light sky that fades to white, with soft clouds. Sits behind a screen's
/// content; [skyHeight] is how far down (0-1 of the screen) the sky reaches.
class SkyBackground extends StatelessWidget {
  const SkyBackground({super.key, required this.child, this.skyHeight = 0.55, this.clouds = true});

  final Widget child;
  final double skyHeight;
  final bool clouds;

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: const [AppColors.skyTop, Color(0xFFE4F2FC), Colors.white],
                stops: [0, skyHeight * 0.6, skyHeight],
              ),
            ),
          ),
        ),
        if (clouds) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _CloudPainter(skyHeight)))),
        child,
      ]);
}

class _CloudPainter extends CustomPainter {
  _CloudPainter(this.skyHeight);

  final double skyHeight;

  // Each cloud: centre (fraction of width, fraction of sky height) and scale.
  static const _clouds = [(0.12, 0.10, 1.0), (0.86, 0.06, 0.8), (0.70, 0.38, 1.25), (0.06, 0.55, 0.9), (0.95, 0.72, 1.1)];

  @override
  void paint(Canvas canvas, Size size) {
    final sky = size.height * skyHeight;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    for (final (x, y, s) in _clouds) {
      final c = Offset(size.width * x, sky * y);
      final r = 26.0 * s;
      canvas.drawCircle(c, r, paint);
      canvas.drawCircle(c + Offset(r * 0.95, r * 0.25), r * 0.8, paint);
      canvas.drawCircle(c + Offset(-r * 0.95, r * 0.3), r * 0.7, paint);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(c.dx - r * 1.6, c.dy, c.dx + r * 1.7, c.dy + r * 0.9), Radius.circular(r)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CloudPainter old) => old.skyHeight != skyHeight;
}

/// Clips the top edge into a row of soft cloud bumps.
class CloudEdgeClipper extends CustomClipper<Path> {
  const CloudEdgeClipper({this.bump = 14});

  final double bump;

  @override
  Path getClip(Size size) {
    final path = Path()..moveTo(0, bump * 2);
    final count = (size.width / 90).ceil().clamp(3, 12);
    final w = size.width / count;
    for (var i = 0; i < count; i++) {
      final x = i * w;
      path.cubicTo(x + w * 0.1, bump * 0.4, x + w * 0.9, bump * 0.4, x + w, bump * 2);
    }
    path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(CloudEdgeClipper old) => old.bump != bump;
}

// ---- surfaces -------------------------------------------------------------

/// White rounded card with a soft shadow.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.color = Colors.white,
    this.borderColor,
    this.radius = 20,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final Color? borderColor;
  final double radius;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor ?? const Color(0xFFEDF1F5), width: borderColor == null ? 1 : 1.5),
    );
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), boxShadow: shadow ? softShadow : null),
      child: Material(
        color: color,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// Small rounded label, e.g. a badge above a heading.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, this.icon, this.color = AppColors.skyDark, this.background});

  final String label;
  final IconData? icon;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: background ?? Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 6)],
          Flexible(
            child: Text(label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13.5)),
          ),
        ]),
      );
}

/// Blue rounded-square button with a darker bottom edge, like a pressable key.
class SquareIconButton extends StatelessWidget {
  const SquareIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 52,
    this.color = AppColors.sky,
    this.edge = AppColors.skyDark,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final Color color;
  final Color edge;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.28);
    return Tooltip(
      message: tooltip,
      child: Container(
        width: size,
        height: size + 4,
        alignment: Alignment.topCenter,
        decoration: BoxDecoration(color: edge, borderRadius: radius),
        child: Material(
          color: color,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onPressed,
            child: SizedBox.square(dimension: size, child: Icon(icon, color: Colors.white, size: size * 0.5)),
          ),
        ),
      ),
    );
  }
}

/// Plays a pronunciation clip.
class SpeakerButton extends StatelessWidget {
  const SpeakerButton({super.key, required this.onPressed, this.size = 48});

  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) =>
      SquareIconButton(icon: Icons.volume_up_rounded, tooltip: 'Listen', onPressed: onPressed, size: size);
}

/// White rounded-square back/close button for screen headers.
class HeaderButton extends StatelessWidget {
  const HeaderButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.line),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onPressed,
            child: SizedBox.square(dimension: 44, child: Icon(icon, size: 22, color: AppColors.ink)),
          ),
        ),
      );
}

/// A stat in a coloured outlined card, e.g. "25 / Total XP".
class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.icon, required this.value, required this.label, required this.color});

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 108,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color, width: 2),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Column(children: [
          Icon(icon, color: color, size: 34),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.ink)),
          Text(label,
              textAlign: TextAlign.center, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 14)),
        ]),
      );
}

/// Streak and XP counters as white pills.
class StatsChips extends StatelessWidget {
  const StatsChips({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Stat(
                icon: Icons.local_fire_department_rounded,
                color: AppColors.orange,
                label: '${state.streak}',
                tooltip: 'Day streak'),
            const SizedBox(width: 8),
            _Stat(icon: Icons.bolt_rounded, color: AppColors.gold, label: '${state.xp} XP', tooltip: 'Total XP'),
          ],
        ),
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.color, required this.label, required this.tooltip});

  final IconData icon;
  final Color color;
  final String label;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 3),
            Text(label, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w900, fontSize: 15)),
          ]),
        ),
      );
}

/// A large emoji used as a friendly illustration until real artwork exists.
class Mascot extends StatelessWidget {
  const Mascot(this.emoji, {super.key, this.size = 120, this.halo = AppColors.skySoft});

  final String emoji;
  final double size;
  final Color halo;

  @override
  Widget build(BuildContext context) => Container(
        width: size * 1.45,
        height: size * 1.45,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [Colors.white, halo, halo.withValues(alpha: 0)], stops: const [0, 0.6, 1]),
        ),
        child: Text(emoji, style: TextStyle(fontSize: size, height: 1.1)),
      );
}

// ---- errors ---------------------------------------------------------------

/// Shows an API error. An expired login sends the learner back to the login screen.
Future<void> handleApiError(BuildContext context, AppState state, Object error) async {
  if (error is ApiException && error.unauthorized) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    await state.logout();
    return;
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
}

/// Error message with a retry button, for screens whose data failed to load.
class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Mascot('🙈', size: 64),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ]),
        ),
      );
}

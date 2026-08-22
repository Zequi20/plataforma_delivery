import 'package:flutter/material.dart';

import '../ui/routeqo_theme.dart';

class RouteqoBrandMark extends StatelessWidget {
  const RouteqoBrandMark({
    super.key,
    this.size = 40,
    this.framed = true,
    this.semanticLabel,
  });

  final double size;
  final bool framed;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final mark = CustomPaint(
      painter: const _RouteqoMarkPainter(),
      size: Size.square(framed ? size * 0.66 : size),
    );
    final content = framed
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: RouteqoColors.ink,
              borderRadius: BorderRadius.circular(size * 0.18),
              border: Border.all(
                color: RouteqoColors.blue.withValues(alpha: 0.55),
              ),
            ),
            child: SizedBox.square(
              dimension: size,
              child: Center(child: mark),
            ),
          )
        : SizedBox.square(dimension: size, child: mark);

    if (semanticLabel case final label?) {
      return Semantics(label: label, image: true, child: content);
    }
    return ExcludeSemantics(child: content);
  }
}

class RouteqoBrandLockup extends StatelessWidget {
  const RouteqoBrandLockup({
    super.key,
    required this.suffix,
    this.markSize = 36,
    this.foregroundColor,
    this.framedMark = true,
  });

  final String suffix;
  final double markSize;
  final Color? foregroundColor;
  final bool framedMark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = foregroundColor ?? theme.colorScheme.onSurface;
    final baseStyle = theme.textTheme.titleMedium?.copyWith(
      color: color,
      fontWeight: FontWeight.w700,
      height: 1,
    );

    return Semantics(
      label: 'routeqo $suffix',
      header: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RouteqoBrandMark(size: markSize, framed: framedMark),
          const SizedBox(width: 10),
          Flexible(
            child: ExcludeSemantics(
              child: Text.rich(
                TextSpan(
                  text: 'routeqo',
                  style: baseStyle,
                  children: [
                    TextSpan(
                      text: ' $suffix',
                      style: baseStyle?.copyWith(fontWeight: FontWeight.w400),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteqoMarkPainter extends CustomPainter {
  const _RouteqoMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);

    final route = Path()
      ..moveTo(6.2, 6.1)
      ..arcToPoint(
        const Offset(5.9, 15),
        radius: const Radius.circular(6.7),
        largeArc: true,
        clockwise: true,
      );
    canvas.drawPath(
      route,
      Paint()
        ..color = RouteqoColors.lime
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawLine(
      const Offset(13.9, 13.9),
      const Offset(19, 19),
      Paint()
        ..color = RouteqoColors.paper
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      const Offset(6.1, 15.2),
      1.6,
      Paint()..color = RouteqoColors.paper,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RouteqoMarkPainter oldDelegate) => false;
}

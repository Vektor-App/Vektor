import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// `docs/ui/logo.svg` in the colours of the theme.
class Logo extends StatelessWidget {
  const Logo({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isLight = colors.brightness == Brightness.light;

    return CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(
        tile: isLight ? colors.primary : colors.primaryContainer,
        road: isLight ? colors.onPrimary : colors.primary,
        payout: AppColors.of(context).sun,
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter({
    required this.tile,
    required this.road,
    required this.payout,
  });

  final Color tile;
  final Color road;
  final Color payout;

  @override
  void paint(Canvas canvas, Size size) {
    const turn = Offset(43, 74);
    const end = Offset(72, 31);
    final line = Paint()
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round;

    canvas
      ..scale(size.width / 100)
      ..drawRRect(
        RRect.fromLTRBR(0, 0, 100, 100, const Radius.circular(25)),
        Paint()..color = tile,
      )
      ..drawLine(
        const Offset(23, 38),
        turn,
        line..color = Color.lerp(tile, road, 0.5)!,
      )
      ..drawLine(turn, end, line..color = road)
      ..drawCircle(end, 12, Paint()..color = payout);
  }

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.tile != tile || old.road != road || old.payout != payout;
}

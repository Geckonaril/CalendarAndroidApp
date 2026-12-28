import 'package:flutter/material.dart';

/// Takvim+ simgesi: takvim yaprağı ve artı işareti.
/// Uygulama simgesiyle (android/…/ic_launcher_foreground.xml) aynı çizimdir.
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 72});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Takvim+',
    image: true,
    child: CustomPaint(size: Size.square(size), painter: const _LogoPainter()),
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Çizim 108 birimlik kare üzerinden ölçeklenir.
    canvas.scale(size.width / 108);

    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF8372F2), Color(0xFF5544C6)],
      ).createShader(const Rect.fromLTWH(0, 0, 108, 108));

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 108, 108),
        const Radius.circular(30),
      ),
      background,
    );

    final white = Paint()..color = Colors.white;
    final purple = Paint()..color = const Color(0xFF5B4ACD);

    // Halkalar
    for (final x in [38.0, 65.0]) {
      canvas.drawRRect(
        RRect.fromLTRBR(x, 24, x + 5, 36, const Radius.circular(2.5)),
        white,
      );
    }

    // Yaprak
    canvas.drawRRect(
      RRect.fromLTRBR(27, 30, 81, 82, const Radius.circular(11)),
      white,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(34, 41, 74, 44.5, const Radius.circular(1.75)),
      Paint()..color = const Color(0xFFD9D3FB),
    );

    // Artı
    canvas
      ..drawRRect(
        RRect.fromLTRBR(50.75, 51, 57.25, 75, const Radius.circular(3.25)),
        purple,
      )
      ..drawRRect(
        RRect.fromLTRBR(42, 59.75, 66, 66.25, const Radius.circular(3.25)),
        purple,
      );
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}

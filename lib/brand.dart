import 'dart:math';
import 'package:flutter/material.dart';
import 'game.dart';

const ink = Color(0xff111942),
    sun = Color(0xffffca28),
    paper = Color(0xfffff8e6),
    blue = Color(0xff087ad3),
    coral = Color(0xffda214e);
TextStyle chunky(double size, [Color color = paper]) =>
    TextStyle(fontFamily: 'Lilita', fontSize: size, color: color, height: 1.1);

class Rays extends CustomPainter {
  const Rays();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xff0066c4), BlendMode.src);
    canvas.translate(size.width / 2, size.height * .35);
    for (int i = 0; i < 20; i++) {
      canvas.drawPath(
        Path()
          ..lineTo(size.longestSide, 0)
          ..lineTo(size.longestSide, size.longestSide * .15)
          ..close(),
        Paint()..color = blue,
      );
      canvas.rotate(pi / 10);
    }
  }

  @override
  bool shouldRepaint(Rays old) => false;
}

class Wave extends CustomClipper<Path> {
  const Wave();
  @override
  Path getClip(Size s) {
    final path = Path()..moveTo(0, 5);
    for (int j = 0; j < 12; j++) {
      path.quadraticBezierTo(
        (j + .5) * s.width / 12,
        j.isEven ? -3 : 13,
        (j + 1) * s.width / 12,
        5,
      );
    }
    return path
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
  }

  @override
  bool shouldReclip(Wave old) => false;
}

class WordCard extends StatelessWidget {
  const WordCard(this.card, {this.play, super.key});
  final String card;
  final ValueChanged<int>? play;
  @override
  Widget build(BuildContext context) {
    final sign = power(card);
    final color = sign == '+'
        ? sun
        : sign == '-'
        ? coral
        : blue;
    return AspectRatio(
      aspectRatio: .77,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(13),
          boxShadow: const [
            BoxShadow(color: Color(0x80091237), offset: Offset(0, 5)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: ink),
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (_, box) => Padding(
                    padding: EdgeInsets.only(top: box.maxHeight / 2 - 5),
                    child: ClipPath(
                      clipper: const Wave(),
                      child: ColoredBox(color: color),
                    ),
                  ),
                ),
              ),
              if (sign != '')
                Center(
                  child: CircleAvatar(
                    radius: 12,
                    backgroundColor: paper,
                    child: Icon(
                      sign == '+' ? Icons.drag_handle : Icons.close,
                      color: sign == '+' ? ink : coral,
                      size: 19,
                    ),
                  ),
                ),
              Column(
                children: [
                  for (int k = 0; k < 2; k++)
                    Expanded(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: play == null ? null : () => play!(k),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  words(card)[k],
                                  style: chunky(
                                    20,
                                    k == 1 && sign == '+' ? ink : Colors.white,
                                  ),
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
          ),
        ),
      ),
    );
  }
}

class Brand extends StatelessWidget {
  const Brand(this.large, {super.key});
  final bool large;
  @override
  Widget build(BuildContext context) {
    final bird = Image.asset(
      'assets/pico.png',
      height: large ? 158 : 52,
      semanticLabel: 'Pico le perroquet',
    );
    final logo = Transform.rotate(
      angle: -.055,
      child: Text(
        'MOJU',
        style: chunky(large ? 86 : 38, sun).copyWith(
          letterSpacing: -2,
          shadows: const [Shadow(color: ink, offset: Offset(0, 5))],
        ),
      ),
    );
    if (!large) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [bird, logo],
      );
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 320,
        height: 255,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            for (final left in [true, false])
              Positioned(
                top: 58,
                left: left ? 24 : 207,
                child: Transform.rotate(
                  angle: left ? -.32 : .32,
                  child: SizedBox(
                    width: 89,
                    child: WordCard(left ? '-Mer/Été' : '+Soleil/Plage'),
                  ),
                ),
              ),
            bird,
            Positioned(top: 132, child: logo),
            Positioned(
              bottom: 0,
              child: Text('Deux voix, un seul mot !', style: chunky(21)),
            ),
          ],
        ),
      ),
    );
  }
}

import 'catalog.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'brand.dart';
import 'version.dart';

class Signature extends StatelessWidget {
  const Signature({super.key});
  String _count(int n) =>
      n < 1000 ? '$n' : '${n ~/ 1000} ${(n % 1000).toString().padLeft(3, '0')}';
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(credits, style: chunky(17), textAlign: TextAlign.center),
      const SizedBox(height: 6),
      Text(
        '${_count(pack.length)} cartes • ${_count(2 * pack.length)} indices',
        style: chunky(17, sun),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 6),
      const Text(
        'Version $appVersion',
        style: TextStyle(color: paper, fontWeight: FontWeight.w600),
      ),
    ],
  );
}

class Intro extends StatefulWidget {
  const Intro(this.done, {super.key});
  final VoidCallback done;
  @override
  State<Intro> createState() => _IntroState();
}

class _IntroState extends State<Intro> {
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer(const Duration(milliseconds: 2400), widget.done);
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: widget.done,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: 306,
                height: 318,
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    Transform.rotate(
                      angle: -.08,
                      child: Image.asset(
                        'assets/pico.png',
                        height: 234,
                        semanticLabel: 'Pico',
                      ),
                    ),
                    Positioned(
                      bottom: 6,
                      child: Transform.rotate(
                        angle: -.055,
                        child: Text(
                          'MOJU',
                          style: chunky(112, sun).copyWith(
                            letterSpacing: -3,
                            shadows: const [
                              Shadow(color: ink, offset: Offset(0, 7)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 38),
            const Signature(),
            const SizedBox(height: 28),
            const Icon(
              Icons.keyboard_double_arrow_right_rounded,
              color: paper,
              semanticLabel: 'Passer',
            ),
          ],
        ),
      ),
    ),
  );
}

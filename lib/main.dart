import 'package:flutter/material.dart';

void main() => runApp(const Moju());

class Moju extends StatelessWidget {
  const Moju({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Moju',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xff5240ba)),
      home: Scaffold(
        backgroundColor: const Color(0xff211c42),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bubble_chart_rounded,
                      size: 96, color: Color(0xffbaffac)),
                  const Text('Moju',
                      style: TextStyle(color: Colors.white, fontSize: 56,
                          fontWeight: FontWeight.w800, letterSpacing: -2)),
                  const SizedBox(height: 32),
                  Builder(
                    builder: (context) => FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xffbaffac),
                        foregroundColor: const Color(0xff211c42),
                      ),
                      onPressed: () => showAboutDialog(
                        context: context,
                        applicationName: 'Moju',
                        applicationVersion: '1.0.0 • Développement',
                      ),
                      icon: const Icon(Icons.info_outline),
                      label: const Text('À propos de Moju'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:math';
import 'package:flutter/material.dart';
import 'game.dart';

class Board extends StatelessWidget {
  const Board(
    this.s,
    this.visible,
    this.toggle,
    this.send,
    this.deal, {
    super.key,
  });
  final Data s;
  final bool visible;
  final VoidCallback toggle, deal;
  final void Function(Data) send;

  @override
  Widget build(BuildContext context) {
    final p = s['phase'], me = s['seat'] - 1;
    final pair = s['pair'] as List, bets = s['bets'] as Map;
    final scores = List<int>.from(s['scores']);
    final host = me == 0;
    final canPlay =
        p == 'open' && !s['blocked'].contains(me) ||
        p == 'reply' && !pair.contains(me);
    void act(String a, {String? card, int? side, int? id}) => send({
      'turn': s['turn'],
      'phase': p,
      'action': a,
      'card': card,
      'side': side,
      'id': id,
    });
    Widget button(String label, String a) =>
        FilledButton(onPressed: () => act(a), child: Text(label));
    Widget tile(String c) {
      final b = power(c);
      final active =
          !pair.contains(me) &&
          !bets.containsKey('$me') &&
          (b == '+' && p == 'yellow' || b == '-' && p == 'red');
      final color = b == '+'
          ? Colors.amber
          : b == '-'
          ? const Color(0xffcb274e)
          : const Color(0xff0867b3);
      return SizedBox(
        width: 112,
        child: Column(
          children: [
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Column(
                  children: [
                    for (var k = 0; k < 2; k++)
                      Material(
                        color: k == 0 ? const Color(0xff25345e) : color,
                        child: InkWell(
                          onTap: canPlay
                              ? () => act('play', card: c, side: k)
                              : null,
                          child: SizedBox(
                            height: 54,
                            width: 106,
                            child: Center(
                              child: FittedBox(
                                child: Text(
                                  words(c)[k],
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: k == 1 && b == '+'
                                        ? Colors.black
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (active)
              FilledButton(
                onPressed: () => act('bet', card: c),
                child: Text(b == '+' ? '= Aussi !' : '× Raté !'),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          "MANCHE  ${s['round']} / 4",
          style: const TextStyle(color: Colors.amber, letterSpacing: 2),
        ),
        if (s['note'] != '') Text(s['note']),
        if (p == 'end') ...[
          for (var i = 0; i < scores.length; i++)
            Text('J${i + 1}     ${scores[i]} pénalité(s)'),
          if (s['round'] == 4)
            Text(
              'Victoire · ${[for (var i = 0; i < scores.length; i++)
                if (scores[i] == scores.reduce(min)) "J${i + 1}"].join(" et ")}',
              style: const TextStyle(fontSize: 24),
            ),
          if (host)
            FilledButton(
              onPressed: deal,
              child: Text(s['round'] == 4 ? 'Rejouer' : 'Manche suivante'),
            ),
        ] else ...[
          for (final word in s['shown'])
            Text(
              word,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
          if ((s['shown'] as List).any((w) => w.contains('· En ')))
            const Text('La réponse doit commencer par la lettre indiquée.'),
          Text(
            {
                  'open': canPlay
                      ? 'Touche un mot et annonce-le.'
                      : 'Laisse un autre joueur engager.',
                  'reply': canPlay
                      ? 'Vite, touche un mot à relier !'
                      : 'Qui va compléter ?',
                  'red':
                      'Rouge × · Parie sur deux réponses différentes avant le décompte.',
                  'yellow':
                      '1, 2, 3… Répondez ensemble ! Jaune = joue en disant le même mot.',
                  'judge': host
                      ? 'Les deux joueurs ont-ils dit le même mot ?'
                      : 'L’hôte valide les réponses.',
                }[p] ??
                '',
          ),
          for (final e in bets.entries)
            if (p == 'judge' && host && e.value == '+')
              CheckboxListTile(
                title: Text('J${int.parse(e.key) + 1} a dit le même mot'),
                value: s['correct'].contains(int.parse(e.key)),
                onChanged: (_) => act('check', id: int.parse(e.key)),
              )
            else
              Text(
                'J${int.parse(e.key) + 1} · ${e.value == "+" ? "Jaune =" : "Rouge ×"}',
              ),
          if (p == 'reply' && (host || pair.contains(me)))
            button('Personne ne complète', 'pass'),
          if (p == 'red') button('Lancer le décompte oral', 'count'),
          if (p == 'yellow' && host) button('Réponses données', 'stop'),
          if (p == 'judge' && host) ...[
            button('Même mot', 'yes'),
            button('Mots différents', 'no'),
          ],
          const SizedBox(height: 12),
          if (visible)
            Wrap(
              spacing: 8,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [for (final c in s['hand']) tile(c)],
            ),
          TextButton(
            onPressed: toggle,
            child: Text(
              visible
                  ? 'Masquer ma main'
                  : "Voir ma main (${s['hand'].length})",
            ),
          ),
        ],
      ],
    );
  }
}

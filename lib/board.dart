import 'brand.dart';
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
    final solo = s['solo'] == true;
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
    Widget tile(String c, double width) {
      final b = power(c);
      final active =
          !pair.contains(me) &&
          !bets.containsKey('$me') &&
          (b == '+' && p == 'yellow' || b == '-' && p == 'red');
      return SizedBox(
        width: width,
        child: Column(
          children: [
            WordCard(
              c,
              play: canPlay ? (k) => act('play', card: c, side: k) : null,
            ),
            if (active)
              FilledButton(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                ),
                onPressed: () => act('bet', card: c),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(b == '+' ? '= Aussi !' : '× Raté !'),
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text("MANCHE  ${s['round']} / 4", style: chunky(18, sun)),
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
          if (solo && s['bot'] != null) ...[
            const SizedBox(height: 10),
            if (s['automatic'] == true)
              Text("J${s['bot']} choisit un mot…", style: chunky(17, sun))
            else
              OutlinedButton(
                onPressed: () => act('bot'),
                child: Text("Faire jouer J${s['bot']}"),
              ),
          ],
          if (solo && p == 'judge')
            const Text('Simule la réponse du duo avec les boutons ci-dessous.'),
          if (p == 'reply' && (host || pair.contains(me)))
            button('Personne ne complète', 'pass'),
          if (p == 'red') button('Lancer le décompte oral', 'count'),
          if (p == 'yellow' && host) button('Réponses données', 'stop'),
          if (p == 'judge' && host) ...[
            button('Même mot', 'yes'),
            const SizedBox(height: 8),
            button('Mots différents', 'no'),
          ],
          const SizedBox(height: 12),
          if (visible)
            LayoutBuilder(
              builder: (_, box) => Wrap(
                spacing: 8,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  for (final c in s['hand']) tile(c, (box.maxWidth - 16.1) / 3),
                ],
              ),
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

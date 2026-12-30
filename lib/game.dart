import 'dart:math';

const pack = [
  'Météo/Français',
  'Moule/Noir',
  '-Astérix/Été',
  '-Sydney/En L',
  '+Tennis/Langue',
  '+Camping/Continent',
  '+Enfant/Animal',
  '-Chambre/Symbole',
  'Mer/École',
  'Transport/Nuit',
  'Chien/Musique',
  'Ville/Sucré',
  'Montagne/Film',
  'Robot/Plage',
  'Sport/Arbre',
  'Cuisine/Vitesse',
  'Froid/Voiture',
  'Ferme/Rond',
  'Feu/Livre',
  'Rouge/Fête',
  'Maison/Neige',
  'Roi/Jungle',
  'Poisson/Vacances',
  'Parfum/Train',
  'Jardin/Jaune',
  'Bruit/Planète',
  'Bébé/Hiver',
  'Forêt/Ballon',
  'Espace/Fruit',
  'Bateau/Chanson',
  'Lune/Vert',
  'Gâteau/Oiseau',
  'Pluie/Paris',
  'Métier/Sable',
  'Voyage/Chapeau',
  'Danse/Chocolat',
  'Eau/Géant',
  'Cheval/Café',
  'Cinéma/Fleur',
  'Soleil/Jeu',
  'Écran/Fromage',
  'Plume/Maison',
  'Chat/Océan',
  'Argent/Désert',
  'Ciel/Bonbon',
  'Insecte/Glace',
  'Fantôme/Pays',
  'Vent/Photo',
  '+En M/Couleur',
  '-Vélo/En P',
  '+Super-héros/Pain',
  '-Pizza/Princesse',
  '+Avion/Étoile',
  '-Château/Blanc',
  '+Cirque/En S',
  '-Pied/Rivière',
  'Magie/Route',
  'Chaud/Boisson',
  'Dragon/Chaussure',
  'Souris/Île',
  '+En B/Orage',
  '-Tour/En C',
  '+Trésor/Orange',
  '-Zoo/Dessert',
];

typedef Data = Map<String, dynamic>;
String power(String c) => '+-'.contains(c[0]) ? c[0] : '';
List<String> words(String c) => c.substring(power(c).length).split('/');

class Game {
  final hands = <List<String>>[];
  final scores = <int>[];
  final pile = <String>[], discard = <String>[];
  final pair = <int>[], blocked = <int>[], correct = <int>[];
  final bets = <int, String>{};
  final shown = <String>[];
  int round = 0, turn = 0;
  String phase = 'lobby', note = '';

  void start(int n) {
    if (n < 3 || n > 8 || !['lobby', 'end'].contains(phase)) return;
    if (round == 4) round = 0;
    if (round++ == 0) {
      scores
        ..clear()
        ..addAll(List.filled(n, 0));
    }
    pile
      ..clear()
      ..addAll(pack)
      ..shuffle(Random.secure());
    discard.clear();
    hands
      ..clear()
      ..addAll(
        List.generate(n, (_) => List.generate(5, (_) => pile.removeLast())),
      );
    blocked.clear();
    next('');
  }

  void next(String result) {
    note = result;
    turn++;
    pair.clear();
    shown.clear();
    bets.clear();
    correct.clear();
    phase = 'open';
  }

  void draw(int i) {
    if (pile.isEmpty) {
      pile
        ..addAll(discard)
        ..shuffle(Random.secure());
      discard.clear();
    }
    if (pile.isNotEmpty) hands[i].add(pile.removeLast());
  }

  Data view(int i) => {
    'phase': phase,
    'round': round,
    'turn': turn,
    'note': note,
    'hand': hands.isEmpty ? <String>[] : [...hands[i]],
    'scores': [...scores],
    'shown': [...shown],
    'pair': [...pair],
    'blocked': [...blocked],
    'bets': {for (final e in bets.entries) e.key.toString(): e.value},
    'correct': [...correct],
  };

  bool act(int i, Data m) {
    if (i < 0 ||
        i >= hands.length ||
        m['turn'] != turn ||
        m['phase'] != phase ||
        phase == 'end') {
      return false;
    }
    final a = m['action'], c = m['card'];
    if (a == 'play' &&
        hands[i].contains(c) &&
        (phase == 'open' && !blocked.contains(i) ||
            phase == 'reply' && !pair.contains(i)) &&
        (m['side'] == 0 || m['side'] == 1) &&
        m['side'] is int) {
      hands[i].remove(c);
      discard.add(c);
      pair.add(i);
      shown.add('J${i + 1} · ${words(c)[m["side"]]}');
      phase = pair.length == 1 ? 'reply' : 'red';
      note = '';
    } else if (a == 'pass' && phase == 'reply' && (i == pair.first || i == 0)) {
      draw(pair.first);
      blocked
        ..clear()
        ..add(pair.first);
      next('Sans réponse · carte remplacée');
    } else if (a == 'bet' &&
        !pair.contains(i) &&
        !bets.containsKey(i) &&
        hands[i].contains(c) &&
        (phase == 'red' && power(c) == '-' ||
            phase == 'yellow' && power(c) == '+')) {
      bets[i] = power(c);
      hands[i].remove(c);
      discard.add(c);
    } else if (a == 'count' && phase == 'red') {
      phase = 'yellow';
    } else if (i == 0 && a == 'stop' && phase == 'yellow') {
      phase = 'judge';
    } else if (i == 0 &&
        phase == 'judge' &&
        a == 'check' &&
        m['id'] is int &&
        bets[m['id']] == '+') {
      if (!correct.remove(m['id'])) correct.add(m['id']);
    } else if (i == 0 && phase == 'judge' && (a == 'yes' || a == 'no')) {
      resolve(a == 'yes');
    } else {
      return false;
    }
    return true;
  }

  void resolve(bool same) {
    if (!same || bets.containsValue('+')) {
      for (final p in pair) {
        draw(p);
      }
    }
    bets.forEach((p, b) {
      if (b == '-' ? same : !same || !correct.contains(p)) {
        draw(p);
        draw(p);
      }
    });
    blocked
      ..clear()
      ..addAll(pair);
    final won = [
      for (var j = 0; j < hands.length; j++)
        if (hands[j].isEmpty) j,
    ];
    if (won.isEmpty) {
      next(same ? 'Même mot !' : 'Mots différents');
      return;
    }
    if (won.any(pair.contains)) {
      for (final p in pair) {
        hands[p].clear();
      }
    }
    for (var j = 0; j < hands.length; j++) {
      scores[j] += hands[j].length;
    }
    phase = 'end';
    note =
        'Manche gagnée par ${[for (var j = 0; j < hands.length; j++)
          if (hands[j].isEmpty) "J${j + 1}"].join(" et ")}';
  }
}

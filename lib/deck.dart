import 'dart:math';
import 'catalog.dart';

/// One draw order shared by all tables hosted on this device and by solo.
class Deck {
  Deck({String? saved, this.onSave, Random? random})
    : _random = random ?? Random.secure() {
    if (saved == null || !_restore(saved)) {
      _order = _mix(List.generate(pack.length, (i) => i));
    }
  }

  final Random _random;
  final void Function(String)? onSave;
  late List<int> _order;
  int _cursor = 0;
  bool _dirty = false;

  bool _restore(String value) {
    final entries = value.split(',');
    const previousSize = 640;
    final size = entries.length - 1;
    if (size != pack.length && size != previousSize) return false;
    final cursor = int.tryParse(entries.removeAt(0));
    if (cursor == null || cursor < 0 || cursor > size) return false;
    final ids = entries.map((x) => int.tryParse(x) ?? -1).toList();
    if (ids.toSet().length != size || ids.any((i) => i < 0 || i >= size)) {
      return false;
    }
    if (size == previousSize) {
      // v1.2 had 128 cards per family. Their order in each family is stable.
      for (int i = 0; i < size; i++) {
        ids[i] = (ids[i] ~/ 128) * families.first.length + ids[i] % 128;
      }
    }
    // Each column must remain a family, with one power every four cards.
    final offset = ids.indexWhere(_special);
    if (offset < 0 || offset >= 4) return false;
    for (int i = 0; i < ids.length; i++) {
      if (ids[i] ~/ families.first.length != i % families.length ||
          _special(ids[i]) != (i % 4 == offset)) {
        return false;
      }
    }
    if (size == previousSize) {
      // Align to a complete 20-card block so family and power slots match.
      // Deal all new cards first, keeping the latest old draws at the back.
      final start = ((cursor + 19) ~/ 20) * 20;
      final added = List.generate(
        pack.length,
        (i) => i,
      ).where((id) => id % families.first.length >= 128).toList();
      _order = [
        ..._mix(added, offset: offset),
        ...ids.skip(start),
        ...ids.take(start),
      ];
      return true;
    }
    _order = ids;
    _cursor = cursor;
    return true;
  }

  static bool _special(int id) =>
      pack[id].startsWith('+') || pack[id].startsWith('-');

  // Round-robin across families, so even hands starting mid-cycle are varied.
  // A random phase puts one or two special cards in any five-card hand.
  List<int> _mix(List<int> ids, {int? offset}) {
    final phase = offset ?? _random.nextInt(4);
    final pools = List.generate(families.length, (_) => [<int>[], <int>[]]);
    for (final id in ids) {
      pools[id ~/ families.first.length][_special(id) ? 1 : 0].add(id);
    }
    for (final pair in pools) {
      for (final pool in pair) {
        pool.shuffle(_random);
      }
    }
    return List.generate(
      ids.length,
      (i) => pools[i % families.length][i % 4 == phase ? 1 : 0].removeLast(),
    );
  }

  String take(Set<String> available) {
    if (available.isEmpty) throw StateError('Pioche vide');
    _dirty = true;
    for (var i = 0; i < 2 * pack.length; i++) {
      if (_cursor == _order.length) {
        // Keep the most recent half out of the next 500 draws.
        final mid = _order.length ~/ 2;
        final phase = _order.indexWhere(_special);
        _order = [
          ..._mix(_order.sublist(0, mid), offset: phase),
          ..._mix(_order.sublist(mid), offset: phase),
        ];
        _cursor = 0;
      }
      final card = pack[_order[_cursor++]];
      // A very long round can span the wrap and still hold an old card.
      if (available.remove(card)) return card;
    }
    throw StateError("Cartes absentes du catalogue");
  }

  /// Persist once per complete action, including a multi-card penalty.
  void checkpoint() {
    if (!_dirty) return;
    _dirty = false;
    onSave?.call([_cursor, ..._order].join(','));
  }
}

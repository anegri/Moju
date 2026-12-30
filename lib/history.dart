import 'package:shared_preferences/shared_preferences.dart';
import 'deck.dart';

/// Only anonymous local card indices and the cursor are saved.
Future<Deck> loadDeck() async {
  const key = 'moju.deck.1000.v1';
  try {
    final prefs = await SharedPreferences.getInstance();
    Future<void> pending = Future.value();
    return Deck(
      saved: prefs.getString(key) ?? prefs.getString('moju.deck.640.v1'),
      onSave: (state) {
        pending = pending.then((_) async {
          try {
            await prefs.setString(key, state);
          } on Exception {
            // Keep the session playable if local storage is unavailable.
          }
        });
      },
    );
  } on Exception {
    return Deck();
  }
}

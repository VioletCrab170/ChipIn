import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local player identity. The [clientId] is stable per install so a player
/// who drops off Wi-Fi rejoins as the same seat with the same balance.
class Profile extends ChangeNotifier {
  Profile._(this._prefs, this.clientId, this._name, this._color);

  final SharedPreferences _prefs;
  final String clientId;
  String _name;
  int _color;

  String get name => _name;
  int get colorIndex => _color;

  static Future<Profile> load() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('clientId');
    if (id == null) {
      final r = Random.secure();
      id = List.generate(12, (_) => r.nextInt(36).toRadixString(36)).join();
      await prefs.setString('clientId', id);
    }
    final rnd = Random();
    return Profile._(
      prefs,
      id,
      prefs.getString('name') ?? '',
      prefs.getInt('color') ?? rnd.nextInt(8),
    );
  }

  set name(String v) {
    _name = v.trim();
    _prefs.setString('name', _name);
    notifyListeners();
  }

  set colorIndex(int v) {
    _color = v;
    _prefs.setInt('color', v);
    notifyListeners();
  }
}

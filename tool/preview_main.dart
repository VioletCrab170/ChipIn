// Visual QA harness: renders ChipIn screens with a fake, offline session.
// Run: flutter run -d chrome -t tool/preview_main.dart
// Pick a screen with ?s=home|setup|lobby|table|bj|cash|summary  (&dark=1)
import 'dart:async';

import 'package:chipin/core/profile.dart';
import 'package:chipin/core/theme.dart';
import 'package:chipin/game/engine.dart';
import 'package:chipin/game/models.dart';
import 'package:chipin/net/session.dart';
import 'package:chipin/ui/screens/home_screen.dart';
import 'package:chipin/ui/screens/host_setup_screen.dart';
import 'package:chipin/ui/screens/lobby_view.dart';
import 'package:chipin/ui/screens/summary_view.dart';
import 'package:chipin/ui/screens/table_view.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeSession extends GameSession {
  FakeSession(GameConfig cfg, {bool host = true})
      : _host = host,
        _engine = GameEngine(GameState(config: cfg, hostId: 'h', players: [])) {
    _engine.join('h', 'Rafi', 0, isHost: true);
    _engine.join('a', 'Nadia', 1);
    _engine.join('b', 'Arjun', 2);
    _engine.join('c', 'Sam Lee', 4);
  }

  final bool _host;
  final GameEngine _engine;
  final _errors = StreamController<String>.broadcast();

  void run(String actor, Map<String, dynamic> a) {
    _engine.apply(actor, a);
    notifyListeners();
  }

  @override
  String get myId => _host ? 'h' : 'a';
  @override
  bool get isHost => _host;
  @override
  GameState get state => _engine.state;
  @override
  LinkStatus get status => LinkStatus.connected;
  @override
  String? get closeReason => null;
  @override
  Stream<String> get errors => _errors.stream;
  @override
  void act(Map<String, dynamic> action) {
    final e = _engine.apply(myId, action);
    if (e != null) _errors.add(e);
    notifyListeners();
  }

  @override
  Future<void> close() async {}
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({'name': 'Rafi', 'color': 0});
  final profile = await Profile.load();
  final s = Uri.base.queryParameters['s'] ?? 'home';
  final dark = Uri.base.queryParameters['dark'] == '1';

  GameConfig cfg(GameType t, MoneyStyle m, String cur) => GameConfig(
        roomName: 'Friday Night Poker',
        gameType: t,
        currencyCode: cur,
        moneyStyle: m,
        startingBalance: 5000,
      );

  Widget screen;
  switch (s) {
    case 'setup':
      screen = HostSetupScreen(profile: profile);
    case 'lobby':
      final f = FakeSession(cfg(GameType.poker, MoneyStyle.chips, 'BDT'),
          host: false);
      screen = LobbyView(session: f, onLeave: () {});
    case 'table' || 'cash' || 'bj' || 'summary':
      final type = s == 'bj' ? GameType.blackjack : GameType.poker;
      final style = s == 'cash' ? MoneyStyle.cash : MoneyStyle.chips;
      final f = FakeSession(cfg(type, style, s == 'cash' ? 'INR' : 'BDT'));
      f.run('h', {'type': 'start'});
      f.run('a', {'type': 'bet', 'amount': 250});
      f.run('b', {'type': 'bet', 'amount': 1275});
      f.run('h', {'type': 'bet', 'amount': 600});
      if (s != 'bj') f.run('c', {'type': 'fold'});
      if (s == 'summary') {
        f.run('h', {
          'type': 'award',
          'winners': ['b']
        });
        f.run('h', {'type': 'end'});
        screen = SummaryView(session: f, onLeave: () {});
      } else {
        screen = TableView(session: f, onLeave: () {});
      }
    default:
      screen = HomeScreen(profile: profile);
  }

  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    home: screen,
  ));
}

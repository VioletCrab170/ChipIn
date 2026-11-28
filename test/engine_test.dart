import 'package:chipin/core/currency.dart';
import 'package:chipin/game/engine.dart';
import 'package:chipin/game/models.dart';
import 'package:flutter_test/flutter_test.dart';

GameEngine _table({GameType type = GameType.poker, bool pca = true}) {
  final e = GameEngine(GameState(
    config: GameConfig(
      roomName: 'T',
      gameType: type,
      currencyCode: 'BDT',
      moneyStyle: MoneyStyle.chips,
      startingBalance: 1000,
      playersCanAward: pca,
    ),
    hostId: 'h',
    players: [],
  ));
  e.join('h', 'Host', 0, isHost: true);
  e.join('a', 'Ana', 1);
  e.join('b', 'Bo', 2);
  return e;
}

int _total(GameState s) =>
    s.players.fold(0, (sum, p) => sum + p.balance) + s.pot;

void main() {
  group('formatting', () {
    test('indian grouping', () {
      expect(groupDigits(1234567, indian: true), '12,34,567');
      expect(groupDigits(1234567), '1,234,567');
      expect(groupDigits(999, indian: true), '999');
    });
    test('money', () {
      expect(formatMoney(1500, Currencies.byCode('USD')), r'$1,500');
      expect(formatMoney(-20, Currencies.byCode('BDT')), '−৳20');
      expect(formatMoney(20, Currencies.byCode('AED'), signed: true),
          '+20 AED');
    });
    test('breakdown', () {
      expect(breakdown(186, [1, 5, 25, 100]), {100: 1, 25: 3, 5: 2, 1: 1});
    });
  });

  group('engine', () {
    test('requires start', () {
      final e = _table();
      expect(e.apply('a', {'type': 'bet', 'amount': 10}), isNotNull);
      expect(e.apply('a', {'type': 'start'}), isNotNull);
      expect(e.apply('h', {'type': 'start'}), isNull);
      expect(e.apply('a', {'type': 'bet', 'amount': 10}), isNull);
    });

    test('bet, award split conserves money', () {
      final e = _table()..apply('h', {'type': 'start'});
      final before = _total(e.state);
      e.apply('a', {'type': 'bet', 'amount': 101});
      e.apply('b', {'type': 'bet', 'amount': 100});
      expect(e.state.pot, 201);
      expect(e.apply('a', {'type': 'bet', 'amount': 5000}), isNotNull);
      expect(
          e.apply('a', {
            'type': 'award',
            'winners': ['a', 'b']
          }),
          isNull);
      expect(e.state.pot, 0);
      expect(_total(e.state), before);
      expect(e.state.player('a')!.balance, 1000);
      expect(e.state.player('b')!.balance, 1000);
      expect(e.state.round, 2);
      expect(e.state.player('a')!.inPot, 0);
    });

    test('players cannot award when disabled', () {
      final e = _table(pca: false)..apply('h', {'type': 'start'});
      e.apply('a', {'type': 'bet', 'amount': 10});
      expect(
          e.apply('a', {
            'type': 'award',
            'winners': ['a']
          }),
          isNotNull);
      expect(
          e.apply('h', {
            'type': 'award',
            'winners': ['a']
          }),
          isNull);
    });

    test('retract and pay', () {
      final e = _table()..apply('h', {'type': 'start'});
      e.apply('a', {'type': 'bet', 'amount': 50});
      expect(e.apply('a', {'type': 'retract', 'amount': 60}), isNotNull);
      expect(e.apply('a', {'type': 'retract', 'amount': 20}), isNull);
      expect(e.state.pot, 30);
      expect(e.apply('a', {'type': 'pay', 'to': 'b', 'amount': 100}), isNull);
      expect(e.state.player('b')!.balance, 1100);
      expect(
          e.apply('a', {'type': 'pay', 'from': 'b', 'to': 'a', 'amount': 1}),
          isNotNull);
    });

    test('blackjack settle', () {
      final e = _table(type: GameType.blackjack)..apply('h', {'type': 'start'});
      e.apply('a', {'type': 'bet', 'amount': 100});
      e.apply('b', {'type': 'bet', 'amount': 100});
      e.apply('h', {'type': 'bet', 'amount': 40});
      expect(
          e.apply(
              'h', {'type': 'settle', 'player': 'a', 'outcome': 'blackjack'}),
          isNull);
      expect(e.state.player('a')!.balance, 1150);
      e.apply('h', {'type': 'settle', 'player': 'b', 'outcome': 'lose'});
      expect(e.state.player('b')!.balance, 900);
      e.apply('h', {'type': 'settle', 'player': 'h', 'outcome': 'push'});
      expect(e.state.player('h')!.balance, 1000);
      expect(e.state.pot, 0);
      expect(e.state.houseBalance, -50);
      expect(
          e.apply('a', {'type': 'settle', 'player': 'a', 'outcome': 'win'}),
          isNotNull);
    });

    test('adjust and kick', () {
      final e = _table()..apply('h', {'type': 'start'});
      e.apply('h', {'type': 'adjust', 'player': 'a', 'delta': 500});
      expect(e.state.player('a')!.balance, 1500);
      expect(e.state.player('a')!.net, 0);
      expect(e.apply('h', {'type': 'adjust', 'player': 'a', 'delta': -2000}),
          isNotNull);
      e.apply('h', {'type': 'kick', 'player': 'b'});
      expect(e.state.player('b'), isNull);
    });

    test('reconnect keeps balance', () {
      final e = _table()..apply('h', {'type': 'start'});
      e.apply('a', {'type': 'bet', 'amount': 300});
      e.setConnected('a', false);
      e.join('a', 'Ana', 1);
      expect(e.state.player('a')!.balance, 700);
      expect(e.state.players.length, 3);
    });

    test('state json roundtrip', () {
      final e = _table()..apply('h', {'type': 'start'});
      e.apply('a', {'type': 'bet', 'amount': 25});
      final copy = GameState.fromJson(e.state.toJson());
      expect(copy.pot, 25);
      expect(copy.players.map((p) => p.name), ['Host', 'Ana', 'Bo']);
      expect(copy.log.length, e.state.log.length);
    });
  });
}

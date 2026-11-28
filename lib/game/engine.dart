import '../core/currency.dart';
import 'models.dart';

/// Pure game rules. Runs only on the host; clients send intents and receive
/// the resulting [GameState]. Every method returns an error string, or null
/// on success, and mutates [state] in place.
class GameEngine {
  GameEngine(this.state);

  final GameState state;

  static const int maxPlayers = 12;

  GameConfig get _cfg => state.config;
  CurrencyInfo get _cur => _cfg.currency;
  String _m(int v) => formatMoney(v, _cur);

  void _log(LogKind kind, String text, {String? actor, int amount = 0}) {
    state.log.add(LogEntry(
      id: state.nextLogId++,
      at: DateTime.now(),
      kind: kind,
      text: text,
      actorId: actor,
      amount: amount,
    ));
    if (state.log.length > GameState.maxLog) {
      state.log.removeRange(0, state.log.length - GameState.maxLog);
    }
  }

  String _name(String id) =>
      id == kHouseId ? 'House' : (state.player(id)?.name ?? 'Someone');

  /// Adds a player, or reconnects an existing one with the same id.
  String? join(String id, String name, int colorIndex, {bool isHost = false}) {
    final existing = state.player(id);
    if (existing != null) {
      existing
        ..connected = true
        ..name = name
        ..colorIndex = colorIndex;
      _log(LogKind.system, '${existing.name} reconnected');
      return null;
    }
    if (state.status == GameStatus.ended) return 'This game has ended';
    if (state.players.length >= maxPlayers) return 'Table is full';
    final start = _cfg.startingBalance;
    state.players.add(Player(
      id: id,
      name: name,
      colorIndex: colorIndex,
      balance: start,
      bought: start,
      isHost: isHost,
    ));
    _log(LogKind.system, '$name joined with ${_m(start)}', actor: id);
    return null;
  }

  void setConnected(String id, bool connected) {
    final p = state.player(id);
    if (p == null || p.connected == connected) return;
    p.connected = connected;
    if (!connected) _log(LogKind.system, '${p.name} disconnected');
  }

  String? apply(String actorId, Map<String, dynamic> action) {
    final actor = state.player(actorId);
    if (actor == null) return 'You are not at this table';
    final isHost = actorId == state.hostId;
    final type = action['type'] as String?;

    // Host-only lifecycle actions that work outside "playing".
    switch (type) {
      case 'start':
        if (!isHost) return 'Only the host can start';
        if (state.status != GameStatus.lobby) return null;
        state.status = GameStatus.playing;
        _log(LogKind.system, 'Game started · ${_cfg.gameType.label}');
        return null;
      case 'end':
        if (!isHost) return 'Only the host can end the game';
        state.status = GameStatus.ended;
        _log(LogKind.system, 'Game ended');
        return null;
      case 'kick':
        if (!isHost) return 'Only the host can remove players';
        final id = action['player'] as String?;
        if (id == null || id == state.hostId) return 'Cannot remove host';
        final p = state.player(id);
        if (p == null) return null;
        state.players.remove(p);
        _log(LogKind.system, '${p.name} left the table');
        return null;
    }

    if (state.status != GameStatus.playing) return 'Game is not running';

    switch (type) {
      case 'bet':
        final amount = _amount(action);
        if (amount == null) return 'Invalid amount';
        if (amount > actor.balance) return 'Not enough money';
        actor
          ..balance -= amount
          ..inPot += amount
          ..folded = false;
        state.pot += amount;
        final allIn = actor.balance == 0 ? ' · ALL IN' : '';
        _log(LogKind.bet, '${actor.name} bet ${_m(amount)}$allIn',
            actor: actorId, amount: amount);
        return null;

      case 'retract':
        final amount = _amount(action);
        if (amount == null) return 'Invalid amount';
        if (amount > actor.inPot) return 'You only have ${_m(actor.inPot)} in';
        actor
          ..balance += amount
          ..inPot -= amount;
        state.pot -= amount;
        _log(LogKind.bet, '${actor.name} took back ${_m(amount)}',
            actor: actorId, amount: -amount);
        return null;

      case 'fold':
        actor.folded = !actor.folded;
        _log(LogKind.system,
            actor.folded ? '${actor.name} folded' : '${actor.name} is back in',
            actor: actorId);
        return null;

      case 'award':
        if (_cfg.gameType == GameType.blackjack && !isHost) {
          return 'Only the host settles blackjack';
        }
        if (!isHost && !_cfg.playersCanAward) {
          return 'Only the host can award the pot';
        }
        if (state.pot <= 0) return 'The pot is empty';
        final winners = (action['winners'] as List? ?? [])
            .cast<String>()
            .where((id) => state.player(id) != null)
            .toSet()
            .toList();
        if (winners.isEmpty) return 'Pick at least one winner';
        final share = state.pot ~/ winners.length;
        var remainder = state.pot - share * winners.length;
        for (final id in winners) {
          final extra = remainder > 0 ? 1 : 0;
          remainder -= extra;
          state.player(id)!.balance += share + extra;
        }
        final total = state.pot;
        final names = winners.map(_name).join(' & ');
        _log(
          LogKind.win,
          winners.length == 1
              ? '$names won ${_m(total)}'
              : '$names split ${_m(total)}',
          actor: winners.first,
          amount: total,
        );
        state.pot = 0;
        _nextRound();
        return null;

      case 'settle':
        if (!isHost) return 'Only the host settles hands';
        final p = state.player(action['player'] as String? ?? '');
        if (p == null) return 'Unknown player';
        final outcome = Outcome.values.byName(action['outcome'] as String);
        final bet = p.inPot;
        if (bet <= 0) return '${p.name} has no bet';
        int payout;
        switch (outcome) {
          case Outcome.win:
            payout = bet * 2;
            state.houseBalance -= bet;
          case Outcome.blackjack:
            final bonus = bet * 3 ~/ 2;
            payout = bet + bonus;
            state.houseBalance -= bonus;
          case Outcome.push:
            payout = bet;
          case Outcome.lose:
            payout = 0;
            state.houseBalance += bet;
        }
        state.pot -= bet;
        p
          ..inPot = 0
          ..balance += payout;
        final text = switch (outcome) {
          Outcome.win => '${p.name} beat the house · +${_m(bet)}',
          Outcome.blackjack =>
            '${p.name} hit BLACKJACK · +${_m(payout - bet)}',
          Outcome.push => '${p.name} pushed · bet returned',
          Outcome.lose => '${p.name} lost ${_m(bet)} to the house',
        };
        _log(outcome == Outcome.lose ? LogKind.pay : LogKind.win, text,
            actor: p.id, amount: payout - bet);
        return null;

      case 'pay':
        final amount = _amount(action);
        if (amount == null) return 'Invalid amount';
        final from = action['from'] as String? ?? actorId;
        final to = action['to'] as String?;
        if (to == null || to == from) return 'Pick who to pay';
        if (from != actorId && !isHost) return 'You can only pay from yourself';
        final usesHouse = from == kHouseId || to == kHouseId;
        if (usesHouse && !isHost) return 'Only the host handles the house';
        if (from != kHouseId) {
          final src = state.player(from);
          if (src == null) return 'Unknown payer';
          if (src.balance < amount) return '${src.name} lacks the money';
          src.balance -= amount;
        } else {
          state.houseBalance -= amount;
        }
        if (to != kHouseId) {
          final dst = state.player(to);
          if (dst == null) {
            // Roll back.
            if (from != kHouseId) {
              state.player(from)!.balance += amount;
            } else {
              state.houseBalance += amount;
            }
            return 'Unknown receiver';
          }
          dst.balance += amount;
        } else {
          state.houseBalance += amount;
        }
        _log(LogKind.pay, '${_name(from)} paid ${_name(to)} ${_m(amount)}',
            actor: from, amount: amount);
        return null;

      case 'adjust':
        if (!isHost) return 'Only the host can top up';
        final p = state.player(action['player'] as String? ?? '');
        if (p == null) return 'Unknown player';
        final delta = action['delta'] as int? ?? 0;
        if (delta == 0) return null;
        if (p.balance + delta < 0) return '${p.name} would go below zero';
        p
          ..balance += delta
          ..bought += delta;
        _log(
          LogKind.adjust,
          delta > 0
              ? '${p.name} bought in ${_m(delta)}'
              : '${p.name} cashed out ${_m(-delta)}',
          actor: p.id,
          amount: delta,
        );
        return null;

      case 'newRound':
        if (!isHost) return 'Only the host starts a new round';
        final carried = state.pot;
        _nextRound();
        if (carried > 0) {
          _log(LogKind.system, '${_m(carried)} carried over in the pot');
        }
        return null;
    }
    return 'Unknown action';
  }

  void _nextRound() {
    state.round++;
    for (final p in state.players) {
      p
        ..inPot = 0
        ..folded = false;
    }
    _log(LogKind.system, 'Round ${state.round}');
  }

  int? _amount(Map<String, dynamic> a) {
    final v = a['amount'];
    if (v is! int || v <= 0) return null;
    return v;
  }
}

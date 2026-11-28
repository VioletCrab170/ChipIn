import '../core/currency.dart';

enum GameType { poker, blackjack, freeform }

enum MoneyStyle { chips, cash }

enum GameStatus { lobby, playing, ended }

/// Blackjack settlement outcomes against the house.
enum Outcome { win, blackjack, push, lose }

/// Pseudo player id for the house / bank in blackjack mode.
const String kHouseId = '__house__';

extension GameTypeX on GameType {
  String get label => switch (this) {
        GameType.poker => 'Poker',
        GameType.blackjack => 'Blackjack',
        GameType.freeform => 'Freeform',
      };
  String get blurb => switch (this) {
        GameType.poker => 'Shared pot. Award it to the winner.',
        GameType.blackjack => 'Everyone plays the house. Settle each hand.',
        GameType.freeform => 'Any game. Bet, pay and split freely.',
      };
}

class GameConfig {
  const GameConfig({
    required this.roomName,
    required this.gameType,
    required this.currencyCode,
    required this.moneyStyle,
    required this.startingBalance,
    this.playersCanAward = true,
  });

  final String roomName;
  final GameType gameType;
  final String currencyCode;
  final MoneyStyle moneyStyle;
  final int startingBalance;

  /// Honor system: any player may award the pot (poker / freeform).
  final bool playersCanAward;

  CurrencyInfo get currency => Currencies.byCode(currencyCode);

  /// Denominations shown in the money tray and used to draw stacks.
  List<int> get denominations {
    final cap = startingBalance <= 0 ? 100000 : startingBalance;
    final source =
        moneyStyle == MoneyStyle.cash ? currency.notes : kChipDenominations;
    var list = source.where((d) => d <= cap).toList();
    if (list.isEmpty) list = [source.first];
    return list.length <= 6 ? list : list.sublist(list.length - 6);
  }

  Map<String, dynamic> toJson() => {
        'roomName': roomName,
        'gameType': gameType.name,
        'currency': currencyCode,
        'style': moneyStyle.name,
        'start': startingBalance,
        'pca': playersCanAward,
      };

  factory GameConfig.fromJson(Map<String, dynamic> j) => GameConfig(
        roomName: j['roomName'] as String,
        gameType: GameType.values.byName(j['gameType'] as String),
        currencyCode: j['currency'] as String,
        moneyStyle: MoneyStyle.values.byName(j['style'] as String),
        startingBalance: j['start'] as int,
        playersCanAward: j['pca'] as bool? ?? true,
      );
}

class Player {
  Player({
    required this.id,
    required this.name,
    required this.colorIndex,
    required this.balance,
    this.inPot = 0,
    this.bought = 0,
    this.folded = false,
    this.connected = true,
    this.isHost = false,
  });

  final String id;
  String name;
  int colorIndex;
  int balance;

  /// Amount this player put in the pot this round.
  int inPot;

  /// Total money given to the player (start + rebuys). Used for net results.
  int bought;
  bool folded;
  bool connected;
  final bool isHost;

  /// Profit/loss. Money sitting in the pot is at risk, so it does not count.
  int get net => balance - bought;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'c': colorIndex,
        'bal': balance,
        'pot': inPot,
        'buy': bought,
        'f': folded,
        'on': connected,
        'h': isHost,
      };

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        id: j['id'] as String,
        name: j['name'] as String,
        colorIndex: j['c'] as int,
        balance: j['bal'] as int,
        inPot: j['pot'] as int,
        bought: j['buy'] as int,
        folded: j['f'] as bool,
        connected: j['on'] as bool,
        isHost: j['h'] as bool,
      );
}

enum LogKind { bet, win, pay, system, adjust }

class LogEntry {
  const LogEntry({
    required this.id,
    required this.at,
    required this.kind,
    required this.text,
    this.actorId,
    this.amount = 0,
  });

  final int id;
  final DateTime at;
  final LogKind kind;
  final String text;
  final String? actorId;
  final int amount;

  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at.millisecondsSinceEpoch,
        'k': kind.name,
        't': text,
        'a': actorId,
        'm': amount,
      };

  factory LogEntry.fromJson(Map<String, dynamic> j) => LogEntry(
        id: j['id'] as int,
        at: DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
        kind: LogKind.values.byName(j['k'] as String),
        text: j['t'] as String,
        actorId: j['a'] as String?,
        amount: j['m'] as int? ?? 0,
      );
}

class GameState {
  GameState({
    required this.config,
    required this.hostId,
    required this.players,
    this.status = GameStatus.lobby,
    this.pot = 0,
    this.round = 1,
    this.houseBalance = 0,
    List<LogEntry>? log,
    this.nextLogId = 1,
  }) : log = log ?? [];

  GameConfig config;
  final String hostId;
  final List<Player> players;
  GameStatus status;
  int pot;
  int round;

  /// House profit/loss in blackjack mode (can be negative).
  int houseBalance;
  final List<LogEntry> log;
  int nextLogId;

  static const int maxLog = 80;

  Player? player(String id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'cfg': config.toJson(),
        'host': hostId,
        'players': players.map((p) => p.toJson()).toList(),
        'status': status.name,
        'pot': pot,
        'round': round,
        'house': houseBalance,
        'log': log.map((e) => e.toJson()).toList(),
        'nlid': nextLogId,
      };

  factory GameState.fromJson(Map<String, dynamic> j) => GameState(
        config: GameConfig.fromJson(j['cfg'] as Map<String, dynamic>),
        hostId: j['host'] as String,
        players: (j['players'] as List)
            .map((e) => Player.fromJson(e as Map<String, dynamic>))
            .toList(),
        status: GameStatus.values.byName(j['status'] as String),
        pot: j['pot'] as int,
        round: j['round'] as int,
        houseBalance: j['house'] as int? ?? 0,
        log: (j['log'] as List)
            .map((e) => LogEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
        nextLogId: j['nlid'] as int,
      );
}

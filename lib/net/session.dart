import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nsd/nsd.dart' as nsd;

import '../core/profile.dart';
import '../game/engine.dart';
import '../game/models.dart';

const int kDefaultPort = 47123;
const String kServiceType = '_chipin._tcp';
const Duration _pingEvery = Duration(seconds: 3);
const Duration _deadAfter = Duration(seconds: 11);

enum LinkStatus { connecting, connected, reconnecting, closed }

/// Common surface the UI talks to, whether this phone hosts or joined.
abstract class GameSession extends ChangeNotifier {
  String get myId;
  bool get isHost;
  GameState? get state;
  LinkStatus get status;

  /// Why the session closed (host left, kicked, network lost).
  String? get closeReason;

  /// Rule violations and network errors, for snackbars.
  Stream<String> get errors;

  void act(Map<String, dynamic> action);
  Future<void> close();

  Player? get me => state?.player(myId);
}

/// Newline-delimited JSON over a TCP socket.
class _Line {
  _Line(this.socket) {
    _sub = utf8.decoder
        .bind(socket)
        .transform(const LineSplitter())
        .listen(_onLine, onError: (_) => _finish(), onDone: _finish);
  }

  final Socket socket;
  late final StreamSubscription<String> _sub;
  void Function(Map<String, dynamic>)? onMessage;
  void Function()? onClosed;
  DateTime lastSeen = DateTime.now();
  bool _closed = false;

  void _onLine(String line) {
    lastSeen = DateTime.now();
    if (line.isEmpty) return;
    try {
      final msg = jsonDecode(line);
      if (msg is Map<String, dynamic>) onMessage?.call(msg);
    } catch (_) {
      // Ignore malformed lines; a peer on another version should not crash us.
    }
  }

  void send(Map<String, dynamic> msg) => sendRaw(jsonEncode(msg));

  void sendRaw(String encoded) {
    if (_closed) return;
    try {
      socket.write('$encoded\n');
    } catch (_) {
      _finish();
    }
  }

  void _finish() {
    if (_closed) return;
    _closed = true;
    _sub.cancel();
    socket.destroy();
    onClosed?.call();
  }

  void close() => _finish();
}

// ---------------------------------------------------------------------------
// Host
// ---------------------------------------------------------------------------

class HostSession extends GameSession {
  HostSession._(this._profile, GameConfig config)
      : _engine = GameEngine(GameState(
          config: config,
          hostId: _profile.clientId,
          players: [],
        )) {
    _engine.join(_profile.clientId, _profile.name, _profile.colorIndex,
        isHost: true);
  }

  final Profile _profile;
  final GameEngine _engine;
  final _errors = StreamController<String>.broadcast();
  final Map<_Line, String?> _peers = {};
  ServerSocket? _server;
  nsd.Registration? _registration;
  Timer? _pinger;
  LinkStatus _status = LinkStatus.connecting;
  String? _closeReason;

  /// LAN addresses players can type in manually if discovery fails.
  List<String> addresses = [];
  int port = kDefaultPort;

  static Future<HostSession> start(Profile profile, GameConfig config) async {
    final s = HostSession._(profile, config);
    await s._listen();
    return s;
  }

  @override
  String get myId => _profile.clientId;
  @override
  bool get isHost => true;
  @override
  GameState get state => _engine.state;
  @override
  LinkStatus get status => _status;
  @override
  String? get closeReason => _closeReason;
  @override
  Stream<String> get errors => _errors.stream;

  Future<void> _listen() async {
    try {
      _server = await ServerSocket.bind(InternetAddress.anyIPv4, kDefaultPort);
    } on SocketException {
      _server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    }
    port = _server!.port;
    _server!.listen(_onClient);

    addresses = await localAddresses();

    try {
      _registration = await nsd.register(nsd.Service(
        name: _serviceName(state.config.roomName),
        type: kServiceType,
        port: port,
        txt: {
          'room': utf8.encode(state.config.roomName),
          'host': utf8.encode(_profile.name),
          'game': utf8.encode(state.config.gameType.name),
          'cur': utf8.encode(state.config.currencyCode),
        },
      ));
    } catch (e) {
      // Discovery is a convenience; manual IP join still works.
      debugPrint('NSD register failed: $e');
    }

    _pinger = Timer.periodic(_pingEvery, (_) => _heartbeat());
    _status = LinkStatus.connected;
    notifyListeners();
  }

  static String _serviceName(String room) {
    final clean = room.replaceAll(RegExp(r'[^\w \-]'), '').trim();
    final base = clean.isEmpty ? 'ChipIn table' : clean;
    return base.length > 40 ? base.substring(0, 40) : base;
  }

  void _onClient(Socket socket) {
    socket.setOption(SocketOption.tcpNoDelay, true);
    final line = _Line(socket);
    _peers[line] = null;
    line.onMessage = (msg) => _onMessage(line, msg);
    line.onClosed = () {
      final id = _peers.remove(line);
      // Only mark offline if no other live socket belongs to this player.
      if (id != null && !_peers.containsValue(id)) {
        _engine.setConnected(id, false);
        _broadcast();
      }
    };
  }

  void _onMessage(_Line line, Map<String, dynamic> msg) {
    switch (msg['t']) {
      case 'hello':
        final id = msg['id'] as String?;
        final name = (msg['name'] as String? ?? '').trim();
        if (id == null || id == myId || name.isEmpty) {
          line
            ..send({'t': 'bye', 'reason': 'Invalid player'})
            ..close();
          return;
        }
        // Drop a stale socket for the same player (fast reconnect).
        for (final e in _peers.entries.toList()) {
          if (e.value == id && e.key != line) {
            _peers[e.key] = null;
            e.key.close();
          }
        }
        final err = _engine.join(id, name, msg['color'] as int? ?? 0);
        if (err != null) {
          line
            ..send({'t': 'bye', 'reason': err})
            ..close();
          return;
        }
        _peers[line] = id;
        _broadcast();
      case 'act':
        final id = _peers[line];
        if (id == null) return;
        final action = msg['a'];
        if (action is! Map<String, dynamic>) return;
        final err = _engine.apply(id, action);
        if (err != null) {
          line.send({'t': 'err', 'msg': err});
        } else {
          _afterAction(action);
        }
      case 'ping':
        break;
    }
  }

  void _afterAction(Map<String, dynamic> action) {
    if (action['type'] == 'kick') {
      final kicked = action['player'];
      for (final e in _peers.entries.toList()) {
        if (e.value == kicked) {
          e.key.send({'t': 'bye', 'reason': 'The host removed you'});
          _peers[e.key] = null;
          e.key.close();
        }
      }
    }
    _broadcast();
  }

  void _heartbeat() {
    final now = DateTime.now();
    for (final line in _peers.keys.toList()) {
      if (now.difference(line.lastSeen) > _deadAfter) {
        line.close();
      } else {
        line.send({'t': 'ping'});
      }
    }
  }

  void _broadcast() {
    final encoded = jsonEncode({'t': 'state', 's': state.toJson()});
    for (final e in _peers.entries) {
      if (e.value != null) e.key.sendRaw(encoded);
    }
    notifyListeners();
  }

  @override
  void act(Map<String, dynamic> action) {
    final err = _engine.apply(myId, action);
    if (err != null) {
      _errors.add(err);
    } else {
      _afterAction(action);
    }
  }

  @override
  Future<void> close() async {
    if (_status == LinkStatus.closed) return;
    _status = LinkStatus.closed;
    _closeReason = 'You closed the table';
    _pinger?.cancel();
    for (final line in _peers.keys.toList()) {
      line
        ..send({'t': 'bye', 'reason': 'The host closed the table'})
        ..close();
    }
    _peers.clear();
    await _server?.close();
    if (_registration != null) {
      try {
        await nsd.unregister(_registration!);
      } catch (_) {}
    }
    notifyListeners();
  }

  @override
  void dispose() {
    close();
    _errors.close();
    super.dispose();
  }
}

/// Private IPv4 addresses of this device, Wi-Fi/hotspot first.
Future<List<String>> localAddresses() async {
  try {
    final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
    final out = <String>[];
    for (final i in ifaces) {
      for (final a in i.addresses) {
        if (a.isLoopback) continue;
        final s = a.address;
        if (s.startsWith('192.168.') ||
            s.startsWith('10.') ||
            RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(s)) {
          final wifi = i.name.contains('wlan') ||
              i.name.contains('ap') ||
              i.name.startsWith('en');
          wifi ? out.insert(0, s) : out.add(s);
        }
      }
    }
    return out;
  } catch (_) {
    return [];
  }
}

// ---------------------------------------------------------------------------
// Client
// ---------------------------------------------------------------------------

class ClientSession extends GameSession {
  ClientSession._(this._profile, this.host, this.port);

  final Profile _profile;
  final String host;
  final int port;
  final _errors = StreamController<String>.broadcast();
  _Line? _line;
  GameState? _state;
  LinkStatus _status = LinkStatus.connecting;
  String? _closeReason;
  Timer? _pinger;
  Timer? _retry;
  bool _everJoined = false;

  /// Connects and completes once the first state arrives (or throws).
  static Future<ClientSession> join(
      Profile profile, String host, int port) async {
    final s = ClientSession._(profile, host, port);
    await s._connect(firstTime: true);
    return s;
  }

  @override
  String get myId => _profile.clientId;
  @override
  bool get isHost => false;
  @override
  GameState? get state => _state;
  @override
  LinkStatus get status => _status;
  @override
  String? get closeReason => _closeReason;
  @override
  Stream<String> get errors => _errors.stream;

  Future<void> _connect({bool firstTime = false}) async {
    final first = Completer<void>();
    try {
      final socket =
          await Socket.connect(host, port, timeout: const Duration(seconds: 5));
      socket.setOption(SocketOption.tcpNoDelay, true);
      final line = _Line(socket);
      _line = line;
      line.onMessage = (msg) {
        switch (msg['t']) {
          case 'state':
            _state = GameState.fromJson(msg['s'] as Map<String, dynamic>);
            _status = LinkStatus.connected;
            _everJoined = true;
            if (!first.isCompleted) first.complete();
            notifyListeners();
          case 'err':
            _errors.add(msg['msg'] as String? ?? 'Error');
          case 'bye':
            _closeReason = msg['reason'] as String? ?? 'Disconnected';
            if (!first.isCompleted) first.completeError(_closeReason!);
            _shutdown();
          case 'ping':
            break;
        }
      };
      line.onClosed = () {
        if (!first.isCompleted) {
          first.completeError(_closeReason ?? 'Connection closed');
        }
        _onDropped();
      };
      line.send({
        't': 'hello',
        'id': _profile.clientId,
        'name': _profile.name,
        'color': _profile.colorIndex,
      });
      _pinger?.cancel();
      _pinger = Timer.periodic(_pingEvery, (_) {
        final l = _line;
        if (l == null) return;
        if (DateTime.now().difference(l.lastSeen) > _deadAfter) {
          l.close();
        } else {
          l.send({'t': 'ping'});
        }
      });
      if (firstTime) {
        await first.future.timeout(const Duration(seconds: 6));
      }
    } catch (e) {
      if (firstTime) {
        _line?.close();
        _pinger?.cancel();
        _status = LinkStatus.closed;
        rethrow;
      }
      _scheduleRetry();
    }
  }

  void _onDropped() {
    _line = null;
    if (_status == LinkStatus.closed) return;
    if (!_everJoined) return;
    _status = LinkStatus.reconnecting;
    notifyListeners();
    _scheduleRetry();
  }

  void _scheduleRetry() {
    if (_status == LinkStatus.closed) return;
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 2), () => _connect());
  }

  void _shutdown() {
    _status = LinkStatus.closed;
    _pinger?.cancel();
    _retry?.cancel();
    final l = _line;
    _line = null;
    l?.close();
    notifyListeners();
  }

  @override
  void act(Map<String, dynamic> action) {
    final l = _line;
    if (l == null || _status != LinkStatus.connected) {
      _errors.add('Not connected — retrying…');
      return;
    }
    l.send({'t': 'act', 'a': action});
  }

  @override
  Future<void> close() async {
    if (_status == LinkStatus.closed) return;
    _closeReason ??= 'You left the table';
    _shutdown();
  }

  @override
  void dispose() {
    close();
    _errors.close();
    super.dispose();
  }
}

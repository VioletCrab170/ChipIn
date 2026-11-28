import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nsd/nsd.dart' as nsd;

import 'session.dart';

class FoundTable {
  const FoundTable({
    required this.key,
    required this.room,
    required this.hostName,
    required this.address,
    required this.port,
    this.gameType,
    this.currency,
  });

  final String key;
  final String room;
  final String hostName;
  final String address;
  final int port;
  final String? gameType;
  final String? currency;
}

/// Finds ChipIn tables advertised over mDNS / Bonjour on the local network.
class TableFinder extends ChangeNotifier {
  nsd.Discovery? _discovery;
  final Map<String, FoundTable> _tables = {};
  String? error;
  bool searching = false;

  List<FoundTable> get tables => _tables.values.toList();

  Future<void> start() async {
    if (_discovery != null) return;
    searching = true;
    error = null;
    notifyListeners();
    try {
      final d = await nsd.startDiscovery(
        kServiceType,
        ipLookupType: nsd.IpLookupType.v4,
      );
      _discovery = d;
      d.addServiceListener((service, status) {
        final key = '${service.name}|${service.type}';
        if (status == nsd.ServiceStatus.lost) {
          _tables.remove(key);
        } else {
          final t = _toTable(key, service);
          if (t != null) _tables[key] = t;
        }
        notifyListeners();
      });
    } catch (e) {
      error = 'Auto-discovery unavailable. Enter the host address instead.';
      searching = false;
      notifyListeners();
    }
  }

  FoundTable? _toTable(String key, nsd.Service s) {
    final port = s.port;
    if (port == null) return null;
    String? addr;
    final addrs = s.addresses ?? const <InternetAddress>[];
    for (final a in addrs) {
      if (a.type == InternetAddressType.IPv4) {
        addr = a.address;
        break;
      }
    }
    addr ??= s.host;
    if (addr == null) return null;
    String? txt(String k) {
      final v = s.txt?[k];
      return v == null ? null : utf8.decode(v, allowMalformed: true);
    }

    return FoundTable(
      key: key,
      room: txt('room') ?? s.name ?? 'Table',
      hostName: txt('host') ?? '',
      address: addr,
      port: port,
      gameType: txt('game'),
      currency: txt('cur'),
    );
  }

  Future<void> stop() async {
    final d = _discovery;
    _discovery = null;
    searching = false;
    if (d != null) {
      try {
        await nsd.stopDiscovery(d);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

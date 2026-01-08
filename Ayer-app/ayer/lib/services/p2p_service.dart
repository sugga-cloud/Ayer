import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'settings_service.dart';

class Peer {
  String name;
  String ip;
  int port;
  int lastSeen;

  Peer({
    required this.name,
    required this.ip,
    required this.port,
    required this.lastSeen,
  });
}

class P2PService {
  static const int discoveryPort = 5555;
  static const int tcpPort = 9090;
  static const String broadcastAddress = '255.255.255.255';

  static final ValueNotifier<List<Peer>> peers = ValueNotifier<List<Peer>>([]);
  static RawDatagramSocket? _discoverySocket;
  static RawDatagramSocket? _broadcaster;
  static ServerSocket? _serverSocket;
  static Socket? _currentSendSocket;
  static Timer? _cleanupTimer;
  static Timer? _broadcastTimer;

  // Start listening for discovery messages
  static Future<void> startDiscoveryListener() async {
    if (_discoverySocket != null) return;

    _discoverySocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, discoveryPort, reuseAddress: true);
    print('P2P: discovery listener bound on port $discoveryPort');
    _discoverySocket?.listen((event) {
      if (event == RawSocketEvent.read) {
        final dg = _discoverySocket!.receive();
        if (dg == null) return;
        try {
          final msg = utf8.decode(dg.data);
          print('P2P: discovery packet from ${dg.address.address}:${dg.port} -> $msg');
          final json = jsonDecode(msg) as Map<String, dynamic>;
          if ((json['app'] ?? '') != 'AYER') return;
          final ip = (json['ip'] as String?) ?? dg.address.address;
          final port = (json['tcpPort'] as int?) ?? tcpPort;
          final name = (json['deviceName'] as String?) ?? (json['hostname'] as String?) ?? ip;

          final key = '$ip:$port';
          final now = DateTime.now().millisecondsSinceEpoch;

          final list = peers.value;
          final idx = list.indexWhere((p) => '${p.ip}:${p.port}' == key);
          if (idx >= 0) {
            list[idx].lastSeen = now;
          } else {
            print('P2P: discovered new peer $name ($ip:$port)');
            list.add(Peer(name: name, ip: ip, port: port, lastSeen: now));
          }
          peers.value = List.from(list);
        } catch (e) {
          print('P2P: discovery parse error: $e');
        }
      }
    });

    // cleanup stale
    _cleanupTimer?.cancel();
    _cleanupTimer = Timer.periodic(Duration(seconds: 5), (_) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final list = peers.value.where((p) => now - p.lastSeen <= 15000).toList();
      peers.value = list;
    });
  }

  // Broadcast presence for discovery
  static Future<void> startBroadcast() async {
    stopBroadcast();
    _broadcaster = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0, reuseAddress: true);
    _broadcastTimer = Timer.periodic(Duration(seconds: 2), (_) async {
      try {
        final ip = await _getLocalIp();
        final payload = jsonEncode({
          'app': 'AYER',
          'deviceName': SettingsService.deviceName.value,
          'hostname': Platform.localHostname,
          'ip': ip,
          'tcpPort': tcpPort,
        });

        final bytes = utf8.encode(payload);

        // send to the global broadcast address
        try {
          _broadcaster?.send(bytes, InternetAddress(broadcastAddress), discoveryPort);
          print('P2P: sent discovery to $broadcastAddress:$discoveryPort -> $payload');
        } catch (e) {
          print('P2P: error sending to $broadcastAddress: $e');
        }

        // Also attempt to send to per-interface /24 broadcast addresses to improve discovery on some networks
        try {
          final interfaces = await NetworkInterface.list(includeLoopback: false, type: InternetAddressType.IPv4);
          for (final intf in interfaces) {
            for (final addr in intf.addresses) {
              final parts = addr.address.split('.');
              if (parts.length == 4) {
                final bcast = '${parts[0]}.${parts[1]}.${parts[2]}.255';
                try {
                  _broadcaster?.send(bytes, InternetAddress(bcast), discoveryPort);
                  print('P2P: sent discovery to $bcast:$discoveryPort');
                } catch (e) {
                  print('P2P: error sending to $bcast: $e');
                }
              }
            }
          }
        } catch (e) {
          print('P2P: error enumerating interfaces for broadcast: $e');
        }
      } catch (e) {
        print('P2P: broadcast timer error: $e');
      }
    });
  }

  static void stopBroadcast() {
    _broadcastTimer?.cancel();
    _broadcastTimer = null;
    _broadcaster?.close();
    _broadcaster = null;
  }

  // Start TCP server to receive files
  static Future<void> startReceiver({Function(String filename, String path, int size)? onStart, Function(int bytes)? onProgress, Function()? onDone}) async {
    if (_serverSocket != null) return;

    _serverSocket = await ServerSocket.bind(InternetAddress.anyIPv4, tcpPort);
    print('P2P: receiver listening on TCP port $tcpPort');
    _serverSocket!.listen((client) {
      print('P2P: incoming connection from ${client.remoteAddress.address}:${client.remotePort}');
      _handleIncoming(client, onStart, onProgress, onDone);
    });
  }

  static Future<void> _handleIncoming(Socket client, Function(String filename, String path, int size)? onStart, Function(int bytes)? onProgress, Function()? onDone) async {
    final pathBuf = <int>[];
    IOSink? fileSink;
    int remaining = 0;
    bool headerParsed = false;
    String? filename;
    File? partialFile;
    var completed = false;

    try {
      await for (final data in client) {
        if (!headerParsed) {
          pathBuf.addAll(data);
          final buf = Uint8List.fromList(pathBuf);
          final idx = _indexOfNewline(buf);
          if (idx == -1) continue;
          final header = utf8.decode(buf.sublist(0, idx));
          final parts = header.split(':');
          if (parts.length >= 3 && parts[0] == 'META') {
            filename = parts[1];
            remaining = int.tryParse(parts[2]) ?? 0;
            print('P2P: receiving $filename size=$remaining from ${client.remoteAddress.address}');
            final dir = await _storageDir();
            final partPath = '${dir.path}/received_${filename}.part';
            final finalPath = '${dir.path}/received_${filename}';

            partialFile = File(partPath);
            // remove any previous partial
            try {
              if (await partialFile.exists()) await partialFile.delete();
            } catch (_) {}

            fileSink = partialFile.openWrite();
            onStart?.call(filename, finalPath, remaining);

            // write rest
            final rest = buf.sublist(idx + 1);
            if (rest.isNotEmpty) {
              fileSink.add(rest);
              remaining -= rest.length;
              onProgress?.call(rest.length);
            }
            headerParsed = true;
            pathBuf.clear();
          } else {
            client.destroy();
            return;
          }
        } else {
          fileSink?.add(data);
          remaining -= data.length;
          onProgress?.call(data.length);
          print('P2P: writing ${data.length} bytes, remaining=$remaining');
        }

        if (headerParsed && remaining <= 0) {
          await fileSink?.flush();
          await fileSink?.close();
          // rename .part -> final
          try {
            final dir = await _storageDir();
            final partPath = '${dir.path}/received_${filename}.part';
            final finalPath = '${dir.path}/received_${filename}';
            final pf = File(partPath);
            if (await pf.exists()) {
              await pf.rename(finalPath);
            }
          } catch (e) {
            print('P2P: error renaming partial file: $e');
          }
          client.destroy();
          print('P2P: received file completed');
          completed = true;
          onDone?.call();
          return;
        }
      }
    } catch (e) {
      print('P2P: incoming handler error: $e');
    } finally {
      try {
        await fileSink?.flush();
      } catch (_) {}
      try {
        await fileSink?.close();
      } catch (_) {}

      if (!completed && partialFile != null) {
        try {
          if (await partialFile.exists()) await partialFile.delete();
        } catch (e) {
          print('P2P: failed to delete partial file: $e');
        }
      }
    }
  }

  static int _indexOfNewline(Uint8List buf) {
    for (var i = 0; i < buf.length; i++) {
      if (buf[i] == 10) return i; // \n
    }
    return -1;
  }

  static Future<void> stopReceiver() async {
    try {
      await _serverSocket?.close();
    } catch (_) {}
    _serverSocket = null;
  }

  // Send file(s) to a peer
  static Future<void> sendFiles(String ip, List<String> filePaths, {Function(String event, dynamic data)? onEvent}) async {
    for (final filePath in filePaths) {
      final file = File(filePath);
      if (!file.existsSync()) continue;
      final filename = file.uri.pathSegments.last;
      final filesize = file.lengthSync();
      Socket? socket;
      try {
        // timeout connect to avoid indefinite hangs
        socket = await Socket.connect(ip, tcpPort).timeout(Duration(seconds: 6));
        _currentSendSocket = socket;
        onEvent?.call('start', {'filename': filename, 'filesize': filesize});
        socket.add(utf8.encode('META:$filename:$filesize\n'));
        final raf = file.openRead();
        await for (final chunk in raf) {
          socket.add(chunk);
          onEvent?.call('progress', {'filename': filename, 'bytes': chunk.length});
        }
        await socket.flush();
        onEvent?.call('end', {'filename': filename});
      } on TimeoutException catch (e) {
        onEvent?.call('error', {'message': 'Connection timed out to $ip:$tcpPort'});
      } catch (e) {
        onEvent?.call('error', {'message': e.toString()});
      } finally {
        try {
          socket?.destroy();
        } catch (_) {}
        if (_currentSendSocket == socket) _currentSendSocket = null;
      }
    }
    _currentSendSocket = null;
  }

  static void abortCurrentSend() {
    try {
      _currentSendSocket?.destroy();
      _currentSendSocket = null;
    } catch (_) {}
  }

  static Future<Directory> _storageDir() async {
    final custom = SettingsService.storagePath.value;
    if (custom.isNotEmpty) return Directory(custom);
    return await getApplicationDocumentsDirectory();
  }

  static Future<String> _getLocalIp() async {
    try {
      final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
      for (final intf in interfaces) {
        for (final addr in intf.addresses) {
          if (!addr.isLoopback && addr.type == InternetAddressType.IPv4) return addr.address;
        }
      }
    } catch (_) {}
    return '127.0.0.1';
  }

  // Public accessor for local IP
  static Future<String> getLocalIp() async => await _getLocalIp();

  // Send a directed discovery packet to a specific host (useful when scanning their QR)
  static Future<void> sendDirectDiscovery(String hostIp, {int? port}) async {
    try {
      print('P2P: sendDirectDiscovery -> $hostIp:$port');
      final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      final ip = await _getLocalIp();
      final payload = jsonEncode({
        'app': 'AYER',
        'deviceName': SettingsService.deviceName.value,
        'hostname': Platform.localHostname,
        'ip': ip,
        'tcpPort': tcpPort,
      });
      final bytes = utf8.encode(payload);
      final target = InternetAddress(hostIp);
      socket.send(bytes, target, port ?? discoveryPort);
      print('P2P: sendDirectDiscovery sent UDP packet to $hostIp');
      // give the socket a moment to send
      await Future.delayed(const Duration(milliseconds: 50));
      socket.close();
    } catch (e) {
      print('P2P: sendDirectDiscovery error: $e');
    }
  }
}

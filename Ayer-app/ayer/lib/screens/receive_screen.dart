// import 'package:ayer/services/settings_service.dart';
// import 'package:flutter/material.dart';
// import '../widgets/receiving_item.dart';
// import '../widgets/video_background.dart';
// import '../widgets/app_header.dart';
// import '../widgets/app_card.dart';
// import '../widgets/action_button.dart';
// import '../services/p2p_service.dart';
// import 'package:qr_flutter/qr_flutter.dart';
// import 'dart:convert';
// import 'dart:io';
// import 'package:path/path.dart' as p;
// import 'package:path_provider/path_provider.dart';
// import 'qr_scan_screen.dart';
// import 'download_screen.dart';
// class ReceiveScreen extends StatefulWidget {
//   const ReceiveScreen({super.key});

//   @override
//   State<ReceiveScreen> createState() => _ReceiveScreenState();
// }

// class _ReceiveScreenState extends State<ReceiveScreen> {
//   final List<Map<String, dynamic>> incoming = [];

//   @override
//   void initState() {
//     super.initState();
//     P2PService.startDiscoveryListener();
//     P2PService.startBroadcast();
//     P2PService.startReceiver(onStart: (filename, path, size) {
//       setState(() {
//         incoming.insert(0, {'name': filename, 'path': path, 'progress': 0.0, 'size': size});
//       });
//     }, onProgress: (bytes) {
//       setState(() {
//         if (incoming.isNotEmpty) {
//           final first = incoming[0];
//           final current = (first['progress'] as double) + bytes / ((first['size'] as int).toDouble());
//           first['progress'] = (current > 1.0) ? 1.0 : current;
//         }
//       });
//     }, onDone: () {});
//   }

//   @override
//   void dispose() {
//     P2PService.stopBroadcast();
//     P2PService.stopReceiver();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: VideoBackground(
//         child: SafeArea(
//           child: AppCard(
//             child: Column(
//               children: [
//                 const AppHeader(showBack: true),

//                 const SizedBox(height: 16),

//                 // Broadcast Icon
//                 Container(
//                   width: 120,
//                   height: 120,
//                   decoration: BoxDecoration(
//                     gradient: LinearGradient(
//                       colors: [
//                         Theme.of(context).primaryColor,
//                         Colors.orange.shade200,
//                       ],
//                     ),
//                     borderRadius: BorderRadius.circular(30),
//                     boxShadow: const [
//                       BoxShadow(
//                         color: Color(0x55228BE6),
//                         blurRadius: 20,
//                         offset: Offset(0, 10),
//                       ),
//                     ],
//                   ),
//                   child: const Icon(
//                     Icons.wifi_tethering,
//                     size: 48,
//                     color: Colors.white,
//                   ),
//                 ),

//                 const SizedBox(height: 18),

//                 const Text(
//                   "Ready to receive",
//                   style: TextStyle(
//                     fontSize: 24,
//                     fontWeight: FontWeight.w800,
//                   ),
//                 ),

//                 const SizedBox(height: 6),

//                 const Text(
//                   "Your device is discoverable",
//                   style: TextStyle(color: Colors.grey),
//                 ),

//                 const Spacer(),

//                 // Receiving Area
//                 Row(
//                   children: [
//                     const Expanded(
//                       child: Text(
//                         "Receiving",
//                         style: TextStyle(
//                           fontWeight: FontWeight.w700,
//                         ),
//                       ),
//                     ),
//                     Container(
//                       padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
//                       decoration: BoxDecoration(
//                         color: Colors.grey.shade200,
//                         borderRadius: BorderRadius.circular(20),
//                       ),
//                       child: Row(
//                         mainAxisSize: MainAxisSize.min,
//                         children: [
//                           const Icon(Icons.download, size: 16, color: Colors.black54),
//                           const SizedBox(width: 6),
//                           Text('${incoming.length}'),
//                         ],
//                       ),
//                     ),
//                   ],
//                 ),

//                 const SizedBox(height: 10),

//                 Expanded(
//                   child: Container(
//                     padding: const EdgeInsets.all(8),
//                     decoration: BoxDecoration(
//                       color: Colors.white.withOpacity(0.02),
//                       borderRadius: BorderRadius.circular(12),
//                     ),
//                     child: incoming.isEmpty
//                         ? Center(
//                             child: Text(
//                               'No incoming transfers',
//                               style: TextStyle(color: Colors.grey.shade400),
//                             ),
//                           )
//                         : ListView(
//                             children: incoming.map((item) {
//                               return Padding(
//                                 padding: const EdgeInsets.symmetric(vertical: 6.0),
//                                 child: ReceivingItem(
//                                   fileName: item['name'] as String,
//                                   progress: item['progress'] as double,
//                                 ),
//                               );
//                             }).toList(),
//                           ),
//                   ),
//                 ),

//                 Row(
//                   children: [
//                     Expanded(
//                       child: ActionButton(
//                         text: "QR Connect",
//                         onTap: () async {
//                           final res = await Navigator.push(context, MaterialPageRoute(builder: (_) => const QRScanScreen()));
//                           if (res == null) return;
//                           print('ReceiveScreen: QR scan result -> $res');
//                           try {
//                             final Map<String, dynamic> payload = Map<String, dynamic>.from(res as Map);
//                             // if payload indicates an http-share, show confirmation before downloading
//                             if ((payload['type'] ?? '') == 'http-share') {
//                               var filesList = (payload['files'] as List).cast<Map<String, dynamic>>();
//                               final accepted = await showDialog<bool>(
//                                 context: context,
//                                 builder: (_) => AlertDialog(
//                                   title: const Text('Accept Files?'),
//                                   content: SizedBox(
//                                     width: double.maxFinite,
//                                     child: Column(
//                                       mainAxisSize: MainAxisSize.min,
//                                       children: [
//                                         const Text('The sender wants to share these files:'),
//                                         const SizedBox(height: 8),
//                                         Flexible(
//                                           child: ListView(
//                                             shrinkWrap: true,
//                                             children: filesList.map((f) {
//                                               final name = f['name'] as String? ?? 'file';
//                                               final size = f['size'] as int?;
//                                               final sizeText = (size != null) ? '${(size / 1024).toStringAsFixed(2)} KB' : 'Unknown size';
//                                               return ListTile(
//                                                 title: Text(name),
//                                                 subtitle: Text(sizeText),
//                                               );
//                                             }).toList(),
//                                           ),
//                                         ),
//                                       ],
//                                     ),
//                                   ),
//                                   actions: [
//                                     TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
//                                     ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Accept')),
//                                   ],
//                                 ),
//                               );

//                               if (accepted != true) return;

//                               final host = (payload['host'] as String?) ?? (payload['ip'] as String?);
//                               if (host != null) {
//                                 print('ReceiveScreen: announcing to host before download -> $host');
//                                 await P2PService.sendDirectDiscovery(host);
//                                 print('ReceiveScreen: announcement sent to $host');
//                               }

//                               // add incoming placeholders and start downloading into the same Receive UI
//                               filesList = (payload['files'] as List).cast<Map<String, dynamic>>();
//                               final dir = await _storageDir();
//                               for (final f in filesList) {
//                                 final name = f['name'] as String? ?? 'file';
//                                 final url = f['url'] as String? ?? '';
//                                 final size = (f['size'] as int?) ?? 0;
//                                 setState(() {
//                                   incoming.insert(0, {'name': name, 'path': p.join(dir.path, name), 'progress': 0.0, 'size': size});
//                                 });
//                                 // start download but don't await others
//                                 _downloadFile(url, name, dir.path, size);
//                               }
//                               return;
//                             } else if (payload['ip'] != null && payload['tcpPort'] != null) {
//                               final ip = payload['ip'] as String;
//                               // announce ourselves directly to the scanned PC so it appears in its device list
//                               print('ReceiveScreen: sending direct discovery to $ip');
//                               await P2PService.sendDirectDiscovery(ip, port: payload['tcpPort'] as int?);
//                               print('ReceiveScreen: direct discovery sent to $ip');
//                               // also add a local incoming placeholder
//                               setState(() {
//                                 incoming.insert(0, {'name': 'Waiting for ${payload['deviceName'] ?? ip}', 'path': '', 'progress': 0.0, 'size': 0});
//                               });
//                             }
//                           } catch (e) {
//                             // ignore
//                           }
//                         },
//                       ),
//                     ),
//                     const SizedBox(width: 8),
//                     Expanded(
//                       child: ActionButton(
//                         text: "Show QR",
//                         onTap: () async {
//                           // build payload and show dialog with QR
//                           final ip = await P2PService.getLocalIp();
//                           final payload = {
//                             'app': 'AYER',
//                             'deviceName': SettingsService.deviceName.value,
//                             'hostname': Platform.localHostname,
//                             'ip': ip,
//                             'tcpPort': P2PService.tcpPort,
//                           };
//                           showDialog(
//                             context: context,
//                             builder: (_) => AlertDialog(
//                               title: const Text('Scan to Connect'),
//                               content: SizedBox(
//                                 width: 300,
//                                 height: 300,
//                                 child: Center(
//                                   child: SingleChildScrollView(
//                                     child: Column(
//                                       children: [
//                                         QrImageView(
//                                           data: jsonEncode(payload),
//                                           version: QrVersions.auto,
//                                           size: 260.0,
//                                         ),
//                                         const SizedBox(height: 8),
//                                         Text((payload['ip'] as String?) ?? ''),
//                                       ],
//                                     ),
//                                   ),
//                                 ),
//                               ),
//                               actions: [
//                                 TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
//                               ],
//                             ),
//                           );
//                         },
//                       ),
//                     ),
//                     const SizedBox(width: 8),
//                     Expanded(child: ActionButton(text: "Done", onTap: () async {
//                       // stop broadcasting and receiver, clear list and go back
//                       try {
//                         P2PService.stopBroadcast();
//                         await P2PService.stopReceiver();
//                       } catch (_) {}
//                       setState(() {
//                         incoming.clear();
//                       });
//                       Navigator.pop(context);
//                     })),
//                   ],
//                 ),

//                 const SizedBox(height: 6),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }

//   Future<Directory> _storageDir() async {
//     final custom = SettingsService.storagePath.value;
//     if (custom.isNotEmpty) return Directory(custom);
//     return await getApplicationDocumentsDirectory();
//   }

//   Future<void> _downloadFile(String url, String name, String destDir, int total) async {
//     final partPath = p.join(destDir, '\$name.part');
//     final finalPath = p.join(destDir, name);
//     final file = File(partPath);
//     try {
//       final req = await HttpClient().getUrl(Uri.parse(url));
//       final resp = await req.close();
//       final sink = file.openWrite();
//       int received = 0;
//       await for (final chunk in resp) {
//         sink.add(chunk);
//         received += chunk.length;
//         // update UI
//         setState(() {
//           final idx = incoming.indexWhere((it) => it['name'] == name && (it['path'] == finalPath || it['path'] == partPath));
//           if (idx >= 0) {
//             final tot = (total > 0) ? total.toDouble() : (incoming[idx]['size'] as int?)?.toDouble() ?? 0.0;
//             incoming[idx]['progress'] = tot > 0 ? (received / tot) : 0.5;
//           }
//         });
//       }
//       await sink.flush();
//       await sink.close();
//       // rename
//       try {
//         if (await file.exists()) await file.rename(finalPath);
//       } catch (e) {
//         print('ReceiveScreen: rename error: $e');
//       }
//       setState(() {
//         final idx = incoming.indexWhere((it) => it['name'] == name);
//         if (idx >= 0) incoming[idx]['progress'] = 1.0;
//       });
//     } catch (e) {
//       print('ReceiveScreen: download error $e');
//       try { if (await file.exists()) await file.delete(); } catch (_) {}
//       setState(() {
//         final idx = incoming.indexWhere((it) => it['name'] == name);
//         if (idx >= 0) incoming.removeAt(idx);
//       });
//     }
//   }
// }
import 'dart:convert';
import 'dart:io';

import 'package:ayer/services/settings_service.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/p2p_service.dart';
import '../widgets/action_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_header.dart';
import '../widgets/receiving_item.dart';
import '../widgets/video_background.dart';
import 'qr_scan_screen.dart';

class ReceiveScreen extends StatefulWidget {
  const ReceiveScreen({super.key});

  @override
  State<ReceiveScreen> createState() => _ReceiveScreenState();
}

class _ReceiveScreenState extends State<ReceiveScreen>
    with SingleTickerProviderStateMixin {
  final List<Map<String, dynamic>> incoming = [];

  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    // Start P2P services
    P2PService.startDiscoveryListener();
    P2PService.startBroadcast();

    P2PService.startReceiver(
      onStart: (filename, path, size) {
        if (!mounted) return;
        setState(() {
          incoming.insert(0, {
            'name': filename,
            'path': path,
            'progress': 0.0,
            'size': size,
          });
        });
      },
      onProgress: (bytes) {
        if (!mounted || incoming.isEmpty) return;
        setState(() {
          final first = incoming.first;
          final current = (first['progress'] as double) +
              bytes / (first['size'] as int).toDouble();
          first['progress'] = current.clamp(0.0, 1.0);
        });
      },
      onDone: () {},
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    P2PService.stopBroadcast();
    P2PService.stopReceiver();
    super.dispose();
  }

  // ─────────────────────────────
  // QR: SHOW MY QR (FIXED)
  // ─────────────────────────────
  Future<void> _showMyQR() async {
  String ip;

  try {
    ip = await P2PService.getLocalIp()
        .timeout(const Duration(seconds: 2));
  } catch (_) {
    ip = "0.0.0.0";
  }

  if (!mounted) return;

  final payload = {
    'app': 'AYER',
    'deviceName': SettingsService.deviceName.value,
    'hostname': Platform.localHostname,
    'ip': ip,
    'tcpPort': P2PService.tcpPort,
  };

  showDialog(
    context: context,
    barrierDismissible: true,
    builder: (_) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      title: const Text(
        'Scan to Connect',
        textAlign: TextAlign.center,
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: 240,
        height: 240,
        child: QrImageView(
          data: jsonEncode(payload),
          version: QrVersions.auto,
          errorCorrectionLevel: QrErrorCorrectLevel.Q,
          size: 220,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

  // ─────────────────────────────
  // QR: CONNECT
  // ─────────────────────────────
  Future<void> _handleQRConnect() async {
    final res = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const QRScanScreen()),
    );

    if (res == null) return;

    await Future.delayed(const Duration(milliseconds: 400));

    try {
      final payload = Map<String, dynamic>.from(res as Map);

      if ((payload['type'] ?? '') == 'http-share') {
        await _startHttpDownload(payload);
      } else if (payload['ip'] != null) {
        await P2PService.sendDirectDiscovery(
          payload['ip'],
          port: payload['tcpPort'],
        );

        setState(() {
          incoming.insert(0, {
            'name':
                'Connecting to ${payload['deviceName'] ?? payload['ip']}...',
            'path': '',
            'progress': 0.0,
            'size': 0,
          });
        });
      }
    } catch (e) {
      debugPrint('QR connect error: $e');
    }
  }

  // ─────────────────────────────
  // HTTP DOWNLOAD
  // ─────────────────────────────
  Future<void> _startHttpDownload(Map<String, dynamic> payload) async {
    final files = (payload['files'] as List)
        .cast<Map<String, dynamic>>();

    final dir = await _storageDir();

    for (final f in files) {
      final name = f['name'] ?? 'file';
      final url = f['url'] ?? '';
      final size = f['size'] ?? 0;

      setState(() {
        incoming.insert(0, {
          'name': name,
          'path': p.join(dir.path, name),
          'progress': 0.0,
          'size': size,
        });
      });

      _downloadFile(url, name, dir.path, size);
    }
  }

  Future<Directory> _storageDir() async {
    final custom = SettingsService.storagePath.value;
    if (custom.isNotEmpty) return Directory(custom);
    return getApplicationDocumentsDirectory();
  }

  Future<void> _downloadFile(
      String url, String name, String destDir, int total) async {
    final partPath = p.join(destDir, '$name.part');
    final finalPath = p.join(destDir, name);
    final file = File(partPath);

    try {
      final req = await HttpClient().getUrl(Uri.parse(url));
      final resp = await req.close();
      final sink = file.openWrite();

      int received = 0;

      await for (final chunk in resp) {
        sink.add(chunk);
        received += chunk.length;

        if (!mounted) continue;

        setState(() {
          final idx = incoming.indexWhere((e) => e['name'] == name);
          if (idx >= 0 && total > 0) {
            incoming[idx]['progress'] = received / total;
          }
        });
      }

      await sink.close();
      await file.rename(finalPath);

      if (mounted) {
        setState(() {
          final idx = incoming.indexWhere((e) => e['name'] == name);
          if (idx >= 0) incoming[idx]['progress'] = 1.0;
        });
      }
    } catch (_) {
      if (await file.exists()) await file.delete();
    }
  }

  // ─────────────────────────────
  // UI
  // ─────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VideoBackground(
        child: SafeArea(
          child: AppCard(
            child: Column(
              children: [
                const AppHeader(showBack: true),

                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        const SizedBox(height: 30),
                        _buildRadarIcon(),
                        const SizedBox(height: 20),
                        const Text(
                          "Ready to receive",
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Text(
                          "Your device is discoverable",
                          style: TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 40),
                        _buildIncomingHeader(),
                        const SizedBox(height: 12),
                        if (incoming.isEmpty)
                          _buildEmptyState()
                        else
                          ...incoming.map(
                            (item) => Padding(
                              padding:
                                  const EdgeInsets.only(bottom: 8.0),
                              child: ReceivingItem(
                                fileName: item['name'],
                                progress: item['progress'],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                _buildBottomActions(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRadarIcon() {
    return ScaleTransition(
      scale: Tween(begin: 0.95, end: 1.05).animate(
        CurvedAnimation(
          parent: _pulseController,
          curve: Curves.easeInOut,
        ),
      ),
      child: Container(
        width: 110,
        height: 110,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Theme.of(context).primaryColor,
              Colors.blueAccent,
            ],
          ),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context)
                  .primaryColor
                  .withAlpha(80),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: const Icon(
          Icons.wifi_tethering,
          size: 48,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildIncomingHeader() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            "RECEIVING",
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: Colors.grey,
              letterSpacing: 1.2,
            ),
          ),
        ),
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            "${incoming.length}",
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(
            Icons.download_for_offline_outlined,
            size: 40,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 8),
          const Text(
            "No active transfers",
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions() {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Column(
        children: [
          ActionButton(
            text: "QR Connect",
            onTap: _handleQRConnect,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ActionButton(
                  text: "My QR",
                  onTap: _showMyQR,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ActionButton(
                  text: "Done",
                  onTap: () => Navigator.pop(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

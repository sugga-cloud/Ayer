import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class QRScanScreen extends StatefulWidget {
  const QRScanScreen({super.key});

  @override
  State<QRScanScreen> createState() => _QRScanScreenState();
}

class _QRScanScreenState extends State<QRScanScreen> {
  MobileScannerController? controller;
  bool _scanned = false;

  @override
  void initState() {
    super.initState();
    controller = MobileScannerController();
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  void _handleBarcode(BarcodeCapture capture) {
    if (_scanned) return;
    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;
    final raw = barcodes.first.rawValue ?? '';
    // log scanned raw payload for debugging
    print('QRScanScreen: scanned raw -> $raw');
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      print('QRScanScreen: decoded JSON -> $json');
      final isAyer = (json['app'] ?? '') == 'AYER';
      final hasHttpShare = (json['type'] ?? '') == 'http-share';
      final hasIp = json['ip'] != null || json['host'] != null || json['tcpPort'] != null;
      if (isAyer && (hasHttpShare || hasIp)) {
        _scanned = true;
        controller?.stop();
        // return payload to caller
        Navigator.of(context).pop(json);
      }
    } catch (_) {
      // ignore non-json QR codes
      print('QRScanScreen: failed to decode JSON from QR');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR')),
      body: MobileScanner(
        controller: controller,
        onDetect: _handleBarcode,
      ),
    );
  }
}

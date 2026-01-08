import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:http/http.dart' as http;
import '../services/settings_service.dart';
import 'package:path_provider/path_provider.dart';

class DownloadScreen extends StatefulWidget {
  final Map<String, dynamic> payload;
  const DownloadScreen({super.key, required this.payload});

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen> {
  late List<Map<String, dynamic>> files;
  final Map<String, double> progress = {};
  bool downloading = false;

  @override
  void initState() {
    super.initState();
    files = (widget.payload['files'] as List).cast<Map<String, dynamic>>();
    _startDownloads();
  }

  Future<Directory> _storageDir() async {
    final custom = SettingsService.storagePath.value;
    if (custom.isNotEmpty) return Directory(custom);
    return await getApplicationDocumentsDirectory();
  }

  Future<void> _startDownloads() async {
    setState(() => downloading = true);
    final dir = await _storageDir();
    for (final f in files) {
      final name = f['name'] as String? ?? 'file';
      final url = f['url'] as String;
      final dest = File(p.join(dir.path, name));
      progress[name] = 0.0;
      setState(() {});
      try {
        final req = await HttpClient().getUrl(Uri.parse(url));
        final resp = await req.close();
        final total = resp.contentLength;
        final sink = dest.openWrite();
        int received = 0;
        await for (final chunk in resp) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            progress[name] = received / total;
          } else {
            progress[name] = 0.5; // unknown
          }
          setState(() {});
        }
        await sink.flush();
        await sink.close();
        progress[name] = 1.0;
        setState(() {});
      } catch (e) {
        progress[name] = -1.0; // error
        setState(() {});
      }
    }
    setState(() => downloading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Downloading')),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                children: files.map((f) {
                  final name = f['name'] as String? ?? 'file';
                  final pval = progress[name] ?? 0.0;
                  return ListTile(
                    title: Text(name),
                    subtitle: pval < 0
                        ? const Text('Failed', style: TextStyle(color: Colors.red))
                        : LinearProgressIndicator(value: pval > 1 ? 1 : pval),
                  );
                }).toList(),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            )
          ],
        ),
      ),
    );
  }
}

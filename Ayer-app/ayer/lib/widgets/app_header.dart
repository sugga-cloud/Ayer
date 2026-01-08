import 'package:flutter/material.dart';
import 'package:ayer/widgets/settings_sheet.dart';
import 'package:ayer/services/settings_service.dart';

class AppHeader extends StatelessWidget {
  final bool showBack;

  const AppHeader({super.key, this.showBack = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            if (showBack)
              IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.pop(context),
              ),
            const SizedBox(width: 8),
            ValueListenableBuilder<String>(
              valueListenable: SettingsService.deviceName,
              builder: (_, name, __) => Text(
                name.isEmpty ? 'Ayer' : name,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Colors.orange,
                ),
              ),
            ),
          ],
        ),
        IconButton(
          icon: const Icon(Icons.settings),
          onPressed: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
              builder: (_) => const SettingsSheet(),
            );
          },
        ),
      ],
    );
  }
}

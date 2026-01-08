import 'package:flutter/material.dart';

class DeviceCard extends StatelessWidget {
  final String name;
  final VoidCallback onTap;

  const DeviceCard({
    super.key,
    required this.name,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).primaryColor),
        ),
        child: Text(
          name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// Widget baris informasi token yang reusable dan efisien.
///
/// SEC-007 (Minggu 15): tombol salin ke clipboard dihapus. Clipboard dapat
/// dibaca aplikasi lain/keyboard pihak ketiga, dan nilai token (meski
/// tersamarkan) tidak memiliki kebutuhan fungsional untuk disalin.
class TokenDisplayTile extends StatelessWidget {
  const TokenDisplayTile({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.black54,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Text(
            value,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: Color(0xFF334155),
            ),
          ),
        ),
      ],
    );
  }
}

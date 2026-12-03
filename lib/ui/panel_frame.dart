import 'package:flutter/material.dart';

import 'press_button.dart';

/// Khung chung cho các bảng menu: tiêu đề, nút đóng, nội dung.
class PanelFrame extends StatelessWidget {
  const PanelFrame({super.key, required this.title, required this.onClose, required this.child});

  final String title;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xF2102226),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF468182), width: 2),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                PressButton(asset: 'assets/ui/btn_close.png', size: 36, onDown: onClose),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(child: child),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// Tombol utama; mengecil sedikit saat ditekan sebagai umpan balik (micro-interaction).
class PrimaryButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;

  const PrimaryButton({super.key, required this.label, this.onPressed, this.loading = false, this.icon});

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = !widget.loading && widget.onPressed != null;
    return Listener(
      onPointerDown: enabled ? (_) => setState(() => pressed = true) : null,
      onPointerUp: (_) => setState(() => pressed = false),
      onPointerCancel: (_) => setState(() => pressed = false),
      child: AnimatedScale(
        scale: pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 100),
        child: SizedBox(
          height: 48,
          width: double.infinity,
          child: ElevatedButton(
            onPressed: widget.loading ? null : widget.onPressed,
            child: widget.loading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.icon != null) ...[Icon(widget.icon, size: 20), const SizedBox(width: 8)],
                      Flexible(child: Text(widget.label, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

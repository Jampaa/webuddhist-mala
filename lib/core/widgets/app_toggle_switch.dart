import 'package:flutter/material.dart';

/// Animated pill toggle, copied from WeBuddhist-app
/// (`lib/shared/widgets/app_toggle_switch.dart`).
class AppToggleSwitch extends StatelessWidget {
  const AppToggleSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.thumbOnColor = Colors.white,
    this.thumbOffColor = Colors.white,
    this.trackOnColor = _trackOnColor,
    this.trackOffColor = _trackOffColor,
    this.width = 64,
    this.height = 32,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color thumbOnColor;
  final Color thumbOffColor;
  final Color trackOnColor;
  final Color trackOffColor;
  final double width;
  final double height;

  static const Color _trackOnColor = Color(0xFF196BF1);
  static const Color _trackOffColor = Color(0xFFADADAD);

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged(!value),
        child: Opacity(
          opacity: onChanged == null ? 0.38 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: width,
            height: height,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height / 2),
              color: value ? trackOnColor : trackOffColor,
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 200),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: height - 4,
                height: height - 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value ? thumbOnColor : thumbOffColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../core/design_system.dart';

/// GlassTextField — styled text input matching the web form-group.
class GlassTextField extends StatefulWidget {
  const GlassTextField({
    super.key,
    required this.label,
    required this.hint,
    this.controller,
    this.onChanged,
    this.textInputAction,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
  });

  final String label;
  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;

  @override
  State<GlassTextField> createState() => _GlassTextFieldState();
}

class _GlassTextFieldState extends State<GlassTextField> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label.toUpperCase(), style: DS.labelUpper),
        const SizedBox(height: 6),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DS.rSm),
            border: Border.all(
              color: _focused ? DS.accent : DS.border,
              width: 1,
            ),
            boxShadow: _focused ? [
              BoxShadow(color: DS.accent.withOpacity(0.18), blurRadius: 12),
            ] : null,
          ),
          child: Focus(
            onFocusChange: (f) => setState(() => _focused = f),
            child: TextField(
              controller: widget.controller,
              onChanged: widget.onChanged,
              textInputAction: widget.textInputAction,
              keyboardType: widget.keyboardType,
              textCapitalization: widget.textCapitalization,
              style: DS.body.copyWith(color: DS.textPrimary),
              cursorColor: DS.accent,
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: DS.body.copyWith(color: DS.textMuted),
                filled: true,
                fillColor: const Color(0xCC0F1937),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DS.rSm),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

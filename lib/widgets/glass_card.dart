import 'dart:ui';
import 'package:flutter/material.dart';
import '../core/design_system.dart';

/// GlassCard — a frosted-glass panel that mirrors the web .card component.
class GlassCard extends StatefulWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius,
    this.borderColor,
    this.glowColor,
    this.onTap,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double? borderRadius;
  final Color? borderColor;
  final Color? glowColor;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final br = widget.borderRadius ?? DS.rLg;
    final bc = _hovered ? DS.borderBright : (widget.borderColor ?? DS.border);

    return GestureDetector(
      onTap: widget.onTap,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit:  (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          margin: widget.margin,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(br),
            border: Border.all(color: bc, width: 1),
            boxShadow: widget.glowColor != null
                ? [BoxShadow(color: widget.glowColor!, blurRadius: 30)]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(br),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: _hovered ? DS.bgGlassHover : DS.bgGlass,
                  borderRadius: BorderRadius.circular(br),
                ),
                padding: widget.padding ?? const EdgeInsets.all(20),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Thin divider with the design system's border colour.
class GlassDivider extends StatelessWidget {
  const GlassDivider({super.key});

  @override
  Widget build(BuildContext context) => Container(
        height: 1,
        color: DS.border,
        margin: const EdgeInsets.symmetric(vertical: 16),
      );
}

/// Compact info row used inside cards.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value, this.valueColor});
  final String label;
  final String value;
  final Color?  valueColor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: DS.bodySm.copyWith(color: DS.textMuted)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value,
                style: DS.bodySm.copyWith(
                  color: valueColor ?? DS.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.right,
              ),
            ),
          ],
        ),
      );
}

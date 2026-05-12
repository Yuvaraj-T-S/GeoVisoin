import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/design_system.dart';
import '../core/providers.dart';
import '../core/api_service.dart';
import '../widgets/glass_card.dart';
import '../widgets/painters.dart';
import '../widgets/buttons.dart';

class VerifyScreen extends StatefulWidget {
  const VerifyScreen({super.key});
  @override State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen>
    with TickerProviderStateMixin {
  late final AnimationController _scanCtrl;
  late final Animation<double>   _scanAnim;
  late final AnimationController _ringCtrl;
  late final Animation<double>   _ringAnim;

  @override
  void initState() {
    super.initState();
    _scanCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
      ..repeat();
    _scanAnim = Tween(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: _scanCtrl, curve: Curves.linear));

    _ringCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
      ..repeat(reverse: true);
    _ringAnim = Tween(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: _ringCtrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _scanCtrl.dispose();
    _ringCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) {
        final p = VerifyProvider();
        p.initCamera();
        p.loadEnrolledCount();
        return p;
      },
      builder: (ctx, _) => Consumer<VerifyProvider>(
        builder: (ctx, p, _) => Scaffold(
          backgroundColor: DS.bgBase,
          appBar: _buildAppBar(ctx, p),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _buildCameraCard(p),
              const SizedBox(height: 16),
              _buildControlRow(p),
              const SizedBox(height: 16),
              _buildResultCard(p),
              const SizedBox(height: 16),
              _buildSystemCard(p),
            ]),
          ),
        ),
      ),
    );
  }

  // ── AppBar ────────────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar(BuildContext ctx, VerifyProvider p) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight),
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: AppBar(
            backgroundColor: DS.bgGlass,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: DS.textSecondary, size: 18),
              onPressed: () {
                p.stopScanning();
                Navigator.pop(ctx);
              },
            ),
            title: Row(children: [
              const Text('🔍', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Text('Live Verification', style: DS.titleMd),
            ]),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _StatusPill(state: p.state),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Camera Card ───────────────────────────────────────────────────────────
  Widget _buildCameraCard(VerifyProvider p) {
    final isMatch   = p.state == VerifyState.match;
    final isNoMatch = p.state == VerifyState.noMatch;

    return GlassCard(
      padding: EdgeInsets.zero,
      borderColor: isMatch   ? DS.success.withOpacity(0.5)
                 : isNoMatch ? DS.danger.withOpacity(0.5)
                 : DS.border,
      glowColor: isMatch   ? DS.successGlow
               : isNoMatch ? DS.dangerGlow
               : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DS.rLg),
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: Stack(fit: StackFit.expand, children: [
            if (p.cameraService.isInitialized)
              CameraPreview(p.cameraService.controller!)
            else
              Container(color: DS.bgSurface,
                child: const Center(child: CircularProgressIndicator(color: DS.accent))),
            // Scan line + pulsing ring overlay
            if (p.isActive)
              AnimatedBuilder(
                animation: Listenable.merge([_scanAnim, _ringAnim]),
                builder: (_, __) => CustomPaint(
                  painter: ScanLinePainter(
                    scanProgress: _scanAnim.value,
                    ringPulse: _ringAnim.value,
                    isMatch: isMatch,
                    isNoMatch: isNoMatch,
                  ),
                ),
              ),
            // Idle overlay
            if (!p.isActive)
              Container(
                decoration: BoxDecoration(
                  color: DS.bgBase.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(DS.rLg),
                ),
                child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.videocam_off_rounded, color: DS.textMuted, size: 40),
                  const SizedBox(height: 8),
                  Text('Press Start to begin', style: DS.body.copyWith(color: DS.textMuted)),
                ])),
              ),
          ]),
        ),
      ),
    );
  }

  // ── Control Row ───────────────────────────────────────────────────────────
  Widget _buildControlRow(VerifyProvider p) {
    return p.isActive
        ? GhostButton(
            label: 'Stop Scanning',
            icon: Icons.stop_circle_outlined,
            fullWidth: true,
            onPressed: p.stopScanning,
          )
        : PrimaryButton(
            label: 'Start Verification',
            icon: Icons.play_circle_outline,
            fullWidth: true,
            onPressed: p.startScanning,
          );
  }

  // ── Result Card ───────────────────────────────────────────────────────────
  Widget _buildResultCard(VerifyProvider p) {
    final r = p.lastResult;
    if (r == null && p.state == VerifyState.idle) {
      return GlassCard(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text('Verification results will appear here',
              style: DS.bodySm.copyWith(color: DS.textMuted)),
          ),
        ),
      );
    }

    final isMatch = p.state == VerifyState.match;
    final color   = isMatch ? DS.success : DS.danger;
    final score   = r?.score ?? 0.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      child: GlassCard(
        borderColor: color.withOpacity(0.4),
        glowColor: color.withOpacity(0.2),
        child: Column(children: [
          // Big status badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              color: color.withOpacity(0.12),
              border: Border.all(color: color.withOpacity(0.4)),
              boxShadow: [BoxShadow(color: color.withOpacity(0.3), blurRadius: 20)],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(isMatch ? Icons.verified_user : Icons.no_accounts,
                color: color, size: 20),
              const SizedBox(width: 8),
              Text(isMatch ? 'MATCH' : 'NO MATCH',
                style: DS.titleMd.copyWith(color: color, letterSpacing: 2.0)),
            ]),
          ),
          const SizedBox(height: 20),

          // Similarity score gauge
          if (r?.score != null) ...[
            ShaderMask(
              shaderCallback: (_) => LinearGradient(
                colors: isMatch
                    ? [DS.success, DS.accentLight]
                    : [DS.danger, DS.warning],
              ).createShader(const Rect.fromLTWH(0, 0, 200, 60)),
              blendMode: BlendMode.srcIn,
              child: Text('${(score * 100).toStringAsFixed(1)}%',
                style: DS.scoreLg.copyWith(color: Colors.white)),
            ),
            Text('Similarity Score',
              style: DS.label.copyWith(color: DS.textMuted, letterSpacing: 1.2)),
            const SizedBox(height: 4),
            // Mini gauge bar
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: score.clamp(0.0, 1.0),
                backgroundColor: DS.bgGlass,
                valueColor: AlwaysStoppedAnimation(color),
                minHeight: 6,
              ),
            ),
          ],

          // Matched user info
          if (isMatch && r != null) ...[
            const SizedBox(height: 16),
            Container(height: 1, color: DS.border),
            const SizedBox(height: 14),
            InfoRow(label: 'Name', value: r.name ?? '—', valueColor: DS.textPrimary),
            InfoRow(label: 'SRN',  value: r.srn  ?? '—', valueColor: DS.accent),
          ],
        ]),
      ),
    );
  }

  // ── System Status Card ────────────────────────────────────────────────────
  Widget _buildSystemCard(VerifyProvider p) {
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.memory, color: DS.accent, size: 18),
          const SizedBox(width: 8),
          Text('System Status', style: DS.titleMd.copyWith(fontSize: 14)),
          const Spacer(),
          Container(
            width: 7, height: 7,
            decoration: const BoxDecoration(
              shape: BoxShape.circle, color: DS.success,
              boxShadow: [BoxShadow(color: DS.success, blurRadius: 6)],
            ),
          ),
          const SizedBox(width: 6),
          Text('Online', style: DS.bodySm.copyWith(color: DS.success, fontSize: 12)),
        ]),
        const SizedBox(height: 12),
        Container(height: 1, color: DS.border),
        const SizedBox(height: 10),
        InfoRow(label: 'Model',       value: 'buffalo_l'),
        InfoRow(label: 'Framework',   value: 'InsightFace + ArcFace'),
        InfoRow(label: 'Backend',     value: 'Flask / Python'),
        InfoRow(label: 'Enrolled',    value: '${p.enrolledCount} users', valueColor: DS.accent),
        InfoRow(label: 'Interval',    value: '1.5 s'),
        InfoRow(label: 'Base URL',    value: ApiService.baseUrl, valueColor: DS.textMuted),
      ]),
    );
  }
}

// ─── Status Pill ─────────────────────────────────────────────────────────────
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.state});
  final VerifyState state;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (state) {
      VerifyState.scanning => ('Scanning', DS.accent),
      VerifyState.match    => ('Match',    DS.success),
      VerifyState.noMatch  => ('No Match', DS.danger),
      VerifyState.error    => ('Error',    DS.warning),
      _                    => ('Idle',     DS.textMuted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        color: color.withOpacity(0.12),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle, color: color,
            boxShadow: [BoxShadow(color: color, blurRadius: 4)],
          )),
        const SizedBox(width: 6),
        Text(label, style: DS.bodySm.copyWith(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

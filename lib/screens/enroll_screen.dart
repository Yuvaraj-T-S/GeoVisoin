import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/design_system.dart';
import '../core/providers.dart';
import '../widgets/buttons.dart';
import '../widgets/glass_card.dart';
import '../widgets/painters.dart';
import '../widgets/text_field.dart';

class EnrollScreen extends StatefulWidget {
  const EnrollScreen({super.key});
  @override State<EnrollScreen> createState() => _EnrollScreenState();
}

class _EnrollScreenState extends State<EnrollScreen>
    with TickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  late final Animation<double>   _pulseAnim;
  late final AnimationController _shimmerCtrl;
  late final Animation<double>   _shimmerAnim;

  final _nameCtrl = TextEditingController();
  final _srnCtrl  = TextEditingController();

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat(reverse: true);
    _pulseAnim = Tween(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));

    _shimmerCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
      ..repeat();
    _shimmerAnim = Tween(begin: 0.0, end: 1.0).animate(_shimmerCtrl);

    final p = context.read<EnrollProvider>();
    p.initCamera().then((_) {
      if (mounted) setState(() {});
    });
    p.fetchUsers();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _shimmerCtrl.dispose();
    _nameCtrl.dispose();
    _srnCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => EnrollProvider()
        ..initCamera()
        ..fetchUsers(),
      builder: (ctx, _) => _buildScaffold(ctx),
    );
  }

  Widget _buildScaffold(BuildContext ctx) {
    return Consumer<EnrollProvider>(
      builder: (ctx, p, _) => Scaffold(
        backgroundColor: DS.bgBase,
        appBar: _buildAppBar(ctx, p),
        body: _buildBody(ctx, p),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext ctx, EnrollProvider p) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight),
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: AppBar(
            backgroundColor: DS.bgGlass,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: DS.textSecondary, size: 18),
              onPressed: () => Navigator.pop(ctx),
            ),
            title: Row(children: [
              const Text('✨', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Text('Face Enrollment', style: DS.titleMd),
            ]),
            actions: [
              if (p.step != EnrollStep.form)
                TextButton(
                  onPressed: p.reset,
                  child: Text('Reset', style: DS.bodySm.copyWith(color: DS.accent)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext ctx, EnrollProvider p) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (p.step == EnrollStep.form) ...[
          _buildFormCard(ctx, p),
          const SizedBox(height: 16),
        ],
        if (p.step == EnrollStep.capturing || p.step == EnrollStep.submitting) ...[
          _buildCameraCard(p),
          const SizedBox(height: 16),
          _buildAngleGuide(p),
          const SizedBox(height: 16),
          _buildProgressCard(p),
        ],
        if (p.step == EnrollStep.done) _buildSuccessBanner(p),
        if (p.step == EnrollStep.error) _buildErrorBanner(p),
        const SizedBox(height: 20),
        _buildUserList(ctx, p),
      ]),
    );
  }

  // ── Form Card ─────────────────────────────────────────────────────────────
  Widget _buildFormCard(BuildContext ctx, EnrollProvider p) {
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: DS.accent.withOpacity(0.15),
              borderRadius: BorderRadius.circular(DS.rSm),
            ),
            child: const Icon(Icons.person_add_alt_1, color: DS.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Text('Register New Face', style: DS.titleMd),
        ]),
        const SizedBox(height: 20),
        GlassTextField(
          label: 'Full Name',
          hint: 'e.g. John Doe',
          controller: TextEditingController(),
          onChanged: (v) => p.name = v,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 14),
        GlassTextField(
          label: 'SRN (Student ID)',
          hint: 'e.g. PES1UG22CS001',
          controller: TextEditingController(),
          onChanged: (v) => p.srn = v,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.characters,
        ),
        const SizedBox(height: 20),
        // Mini camera preview
        if (p.cameraService.isInitialized) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(DS.rMd),
            child: SizedBox(
              height: 200,
              child: Stack(fit: StackFit.expand, children: [
                CameraPreview(p.cameraService.controller!),
                AnimatedBuilder(
                  animation: _pulseAnim,
                  builder: (_, __) => CustomPaint(
                    painter: FaceBoxPainter(faceDetected: false, pulse: _pulseAnim.value),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),
        ],
        PrimaryButton(
          label: 'Start 5-Angle Capture',
          icon: Icons.camera_alt,
          fullWidth: true,
          onPressed: (p.name.isNotEmpty && p.srn.isNotEmpty) ? p.startCapture : null,
        ),
      ]),
    );
  }

  // ── Camera + Countdown Card ───────────────────────────────────────────────
  Widget _buildCameraCard(EnrollProvider p) {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DS.rLg),
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: Stack(fit: StackFit.expand, children: [
            if (p.cameraService.isInitialized)
              CameraPreview(p.cameraService.controller!),
            // Bounding box
            AnimatedBuilder(
              animation: _pulseAnim,
              builder: (_, __) => CustomPaint(
                painter: FaceBoxPainter(faceDetected: true, pulse: _pulseAnim.value),
              ),
            ),
            // Flash overlay
            AnimatedOpacity(
              duration: const Duration(milliseconds: 80),
              opacity: p.isFlashing ? 0.85 : 0.0,
              child: Container(color: Colors.white),
            ),
            // Countdown overlay
            if (p.step == EnrollStep.capturing)
              Center(
                child: Container(
                  width: 100, height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: DS.bgBase.withOpacity(0.7),
                    border: Border.all(color: DS.accent, width: 2),
                    boxShadow: DS.glowBlue(),
                  ),
                  child: Center(
                    child: Text('${p.countdown}',
                      style: DS.displayLg.copyWith(fontSize: 52, color: DS.accent)),
                  ),
                ),
              ),
            // Submitting overlay
            if (p.step == EnrollStep.submitting)
              Container(
                color: DS.bgBase.withOpacity(0.8),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const CircularProgressIndicator(color: DS.accent),
                  const SizedBox(height: 16),
                  Text('Processing embeddings…', style: DS.body),
                ]),
              ),
          ]),
        ),
      ),
    );
  }

  // ── Angle Guide ───────────────────────────────────────────────────────────
  Widget _buildAngleGuide(EnrollProvider p) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Angle Guide', style: DS.label.copyWith(letterSpacing: 1.2)),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(EnrollProvider.angles.length, (i) {
            final angle  = EnrollProvider.angles[i];
            final done   = i < p.currentAngle;
            final active = i == p.currentAngle;
            return _AngleStep(
              emoji: angle['emoji']!,
              label: angle['label']!,
              done: done,
              active: active && p.step == EnrollStep.capturing,
            );
          }),
        ),
        const SizedBox(height: 10),
        if (p.step == EnrollStep.capturing)
          Center(child: Text(
            EnrollProvider.angles[p.currentAngle]['hint']!,
            style: DS.bodySm.copyWith(color: DS.accent),
          )),
      ]),
    );
  }

  // ── Progress Card ─────────────────────────────────────────────────────────
  Widget _buildProgressCard(EnrollProvider p) {
    final progress = p.capturedFrames.length / EnrollProvider.angles.length;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Progress', style: DS.label),
          const Spacer(),
          Text('${p.capturedFrames.length} / ${EnrollProvider.angles.length}',
            style: DS.bodySm.copyWith(color: DS.accent, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: _shimmerAnim,
          builder: (_, __) => SizedBox(
            height: 7,
            child: CustomPaint(
              painter: ShimmerProgressPainter(
                progress: progress,
                shimmer: _shimmerAnim.value,
              ),
              size: const Size(double.infinity, 7),
            ),
          ),
        ),
      ]),
    );
  }

  // ── Success Banner ────────────────────────────────────────────────────────
  Widget _buildSuccessBanner(EnrollProvider p) {
    return GlassCard(
      borderColor: DS.success.withOpacity(0.4),
      glowColor: DS.successGlow,
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: DS.success.withOpacity(0.15),
          ),
          child: const Icon(Icons.check_circle, color: DS.success, size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Enrollment Successful!', style: DS.titleMd.copyWith(color: DS.success)),
          const SizedBox(height: 4),
          Text(p.successMessage ?? '', style: DS.bodySm),
        ])),
      ]),
    );
  }

  // ── Error Banner ──────────────────────────────────────────────────────────
  Widget _buildErrorBanner(EnrollProvider p) {
    return GlassCard(
      borderColor: DS.danger.withOpacity(0.4),
      glowColor: DS.dangerGlow,
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: DS.danger.withOpacity(0.15),
          ),
          child: const Icon(Icons.error_outline, color: DS.danger, size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Enrollment Failed', style: DS.titleMd.copyWith(color: DS.danger)),
          const SizedBox(height: 4),
          Text(p.errorMessage ?? '', style: DS.bodySm),
        ])),
        GhostButton(label: 'Retry', onPressed: p.reset),
      ]),
    );
  }

  // ── Enrolled Users List ───────────────────────────────────────────────────
  Widget _buildUserList(BuildContext ctx, EnrollProvider p) {
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.people_alt_outlined, color: DS.accent, size: 20),
          const SizedBox(width: 8),
          Text('Enrolled Users', style: DS.titleMd),
          const Spacer(),
          if (p.loadingUsers)
            const SizedBox(width: 16, height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: DS.accent)),
          if (!p.loadingUsers)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: DS.accent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: DS.accent.withOpacity(0.4)),
              ),
              child: Text('${p.users.length}',
                style: DS.mono.copyWith(fontSize: 11)),
            ),
        ]),
        const SizedBox(height: 12),
        Container(height: 1, color: DS.border),
        if (p.users.isEmpty && !p.loadingUsers)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('No users enrolled yet.',
              style: DS.bodySm.copyWith(color: DS.textMuted))),
          ),
        ...p.users.map((u) => _UserRow(user: u,
          onDelete: () async {
            final ok = await p.deleteUser(u.srn);
            if (mounted && !ok) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(content: Text('Failed to delete ${u.name}')));
            }
          })),
      ]),
    );
  }
}

// ─── Angle Step Widget ───────────────────────────────────────────────────────
class _AngleStep extends StatelessWidget {
  const _AngleStep({
    required this.emoji, required this.label,
    required this.done,  required this.active,
  });
  final String emoji, label;
  final bool done, active;

  @override
  Widget build(BuildContext context) {
    final color = done ? DS.success : (active ? DS.accent : DS.textMuted);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(DS.rMd),
        border: Border.all(color: color.withOpacity(0.6)),
        color: done  ? DS.success.withOpacity(0.1)
             : active ? DS.accent.withOpacity(0.12)
             : Colors.transparent,
        boxShadow: active ? [BoxShadow(color: DS.accent.withOpacity(0.3), blurRadius: 16)] : null,
      ),
      child: Column(children: [
        done
          ? const Icon(Icons.check, color: DS.success, size: 24)
          : Text(emoji, style: const TextStyle(fontSize: 22)),
        const SizedBox(height: 4),
        Text(label, style: DS.label.copyWith(color: color, fontSize: 10)),
      ]),
    );
  }
}

// ─── User Row ────────────────────────────────────────────────────────────────
class _UserRow extends StatelessWidget {
  const _UserRow({required this.user, required this.onDelete});
  final dynamic user;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final date = user.enrolledAt.length > 10 ? user.enrolledAt.substring(0, 10) : user.enrolledAt;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: DS.accent.withOpacity(0.15),
            border: Border.all(color: DS.border),
          ),
          child: Center(child: Text(user.name[0].toUpperCase(),
            style: DS.titleMd.copyWith(color: DS.accent, fontSize: 15))),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(user.name, style: DS.bodySm.copyWith(
            color: DS.textPrimary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: DS.accent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: DS.accent.withOpacity(0.4)),
              ),
              child: Text(user.srn, style: DS.mono.copyWith(fontSize: 10)),
            ),
            const SizedBox(width: 8),
            Text(date, style: DS.bodySm.copyWith(color: DS.textMuted, fontSize: 11)),
          ]),
        ])),
        DangerIconButton(onPressed: onDelete),
      ]),
    );
  }
}


import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/design_system.dart';
import '../widgets/buttons.dart';
import 'enroll_screen.dart';
import 'verify_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final Animation<double> _floatAnim;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 3800))
      ..repeat(reverse: true);
    _floatAnim = Tween(begin: 0.0, end: -14.0)
        .animate(CurvedAnimation(parent: _floatCtrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    super.dispose();
  }

  static const _features = [
    {'icon': '📸', 'title': 'Multi-Angle Capture', 'desc': 'Captures your face from 5 angles for a robust, pose-invariant embedding.'},
    {'icon': '⚡', 'title': 'GPU Accelerated',     'desc': 'NVIDIA CUDA via ONNX Runtime. The buffalo_l model runs in milliseconds.'},
    {'icon': '🔢', 'title': '512-D Embeddings',    'desc': 'ArcFace 512-dim vectors stored in SQLite for fast cosine lookup.'},
    {'icon': '🎯', 'title': 'Real-Time Verify',    'desc': 'Frames sent every 1.5 s and matched against all enrolled users.'},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DS.bgBase,
      body: Stack(children: [
        // Ambient radial glow
        Positioned.fill(child: CustomPaint(painter: _BgGlowPainter())),
        // Content
        SafeArea(
          child: Column(children: [
            _buildNavBar(context),
            Expanded(child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(children: [
                const SizedBox(height: 32),
                _buildHero(),
                const SizedBox(height: 48),
                _buildFeatureGrid(),
                const SizedBox(height: 40),
              ]),
            )),
          ]),
        ),
      ]),
    );
  }

  Widget _buildNavBar(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: DS.bgGlass,
            border: Border(bottom: BorderSide(color: DS.border)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(children: [
            _PulsingDot(),
            const SizedBox(width: 8),
            Text('FaceID System', style: DS.titleMd),
            const Spacer(),
            _NavLink(label: 'Home',   active: true),
            _NavLink(label: 'Enroll', onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const EnrollScreen()))),
            _NavLink(label: 'Verify', onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const VerifyScreen()))),
          ]),
        ),
      ),
    );
  }

  Widget _buildHero() {
    return Column(children: [
      AnimatedBuilder(
        animation: _floatAnim,
        builder: (_, __) => Transform.translate(
          offset: Offset(0, _floatAnim.value),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: DS.accent.withOpacity(0.1),
              boxShadow: DS.glowBlue(intensity: 0.8),
              border: Border.all(color: DS.border),
            ),
            child: const Text('🪪', style: TextStyle(fontSize: 64)),
          ),
        ),
      ).animate().fadeIn(duration: 600.ms).scale(begin: const Offset(0.8, 0.8)),

      const SizedBox(height: 32),

      ShaderMask(
        shaderCallback: (r) => DS.heroGradient.createShader(r),
        blendMode: BlendMode.srcIn,
        child: Text('Secure Facial\nRecognition',
          style: DS.displayLg.copyWith(color: Colors.white, height: 1.1),
          textAlign: TextAlign.center),
      ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.2),

      const SizedBox(height: 16),

      Text(
        'Powered by InsightFace — a state-of-the-art deep-learning '
        'face analysis framework. Enroll once, verify instantly.',
        style: DS.body.copyWith(fontSize: 15, height: 1.7),
        textAlign: TextAlign.center,
      ).animate().fadeIn(delay: 350.ms),

      const SizedBox(height: 32),

      Wrap(
        spacing: 12, runSpacing: 12,
        alignment: WrapAlignment.center,
        children: [
          PrimaryButton(
            label: 'Enroll a New Face',
            icon: Icons.face_retouching_natural,
            onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const EnrollScreen())),
          ),
          GhostButton(
            label: 'Verify Identity',
            icon: Icons.manage_search_rounded,
            onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const VerifyScreen())),
          ),
        ],
      ).animate().fadeIn(delay: 500.ms).slideY(begin: 0.15),
    ]);
  }

  Widget _buildFeatureGrid() {
    return Column(children: [
      Row(children: [
        Expanded(child: _FeatureCard(data: _features[0])),
        const SizedBox(width: 12),
        Expanded(child: _FeatureCard(data: _features[1])),
      ]).animate().fadeIn(delay: 650.ms).slideY(begin: 0.15),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _FeatureCard(data: _features[2])),
        const SizedBox(width: 12),
        Expanded(child: _FeatureCard(data: _features[3])),
      ]).animate().fadeIn(delay: 800.ms).slideY(begin: 0.15),
    ]);
  }
}

// ─── Feature Card ─────────────────────────────────────────────────────────
class _FeatureCard extends StatefulWidget {
  const _FeatureCard({required this.data});
  final Map<String, String> data;
  @override State<_FeatureCard> createState() => _FeatureCardState();
}

class _FeatureCardState extends State<_FeatureCard> {
  bool _hovered = false;
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit:  (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        transform: Matrix4.translationValues(0, _hovered ? -4 : 0, 0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(DS.rMd),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _hovered ? DS.bgGlassHover : DS.bgGlass,
                borderRadius: BorderRadius.circular(DS.rMd),
                border: Border.all(color: _hovered ? DS.borderBright : DS.border),
                boxShadow: _hovered ? DS.glowBlue(intensity: 0.5) : null,
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.data['icon']!, style: const TextStyle(fontSize: 32)),
                const SizedBox(height: 10),
                Text(widget.data['title']!, style: DS.titleMd.copyWith(fontSize: 14)),
                const SizedBox(height: 6),
                Text(widget.data['desc']!, style: DS.bodySm),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Pulsing Brand Dot ─────────────────────────────────────────────────────
class _PulsingDot extends StatefulWidget {
  @override State<_PulsingDot> createState() => _PulsingDotState();
}
class _PulsingDotState extends State<_PulsingDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: 2.seconds)..repeat(reverse: true);
  }
  @override void dispose() { _c.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, __) => Container(
      width: 8, height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle, color: DS.accent,
        boxShadow: [BoxShadow(color: DS.accent, blurRadius: 6 + _c.value * 6)],
      ),
    ),
  );
}

// ─── Nav Link ─────────────────────────────────────────────────────────────
class _NavLink extends StatefulWidget {
  const _NavLink({required this.label, this.active = false, this.onTap});
  final String label; final bool active; final VoidCallback? onTap;
  @override State<_NavLink> createState() => _NavLinkState();
}
class _NavLinkState extends State<_NavLink> {
  bool _hovered = false;
  @override Widget build(BuildContext context) {
    final on = widget.active || _hovered;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit:  (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(left: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DS.rSm),
            color: on ? DS.accent.withOpacity(0.12) : Colors.transparent,
          ),
          child: Text(widget.label,
            style: DS.bodySm.copyWith(
              color: on ? DS.accent : DS.textSecondary,
              fontWeight: FontWeight.w500)),
        ),
      ),
    );
  }
}

// ─── Background Glow ──────────────────────────────────────────────────────
class _BgGlowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(size.width * 0.2, size.height * 0.25), size.width * 0.7,
      Paint()..shader = RadialGradient(
        colors: [DS.accent.withOpacity(0.08), Colors.transparent],
      ).createShader(Rect.fromCircle(
        center: Offset(size.width * 0.2, size.height * 0.25), radius: size.width * 0.7)));
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.75), size.width * 0.6,
      Paint()..shader = RadialGradient(
        colors: [DS.accent.withOpacity(0.06), Colors.transparent],
      ).createShader(Rect.fromCircle(
        center: Offset(size.width * 0.85, size.height * 0.75), radius: size.width * 0.6)));
  }
  @override bool shouldRepaint(_) => false;
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'api_service.dart';
import 'camera_service.dart';

// ────────────────────────────────────────────────────────────────────────────
// ENROLLMENT PROVIDER
// ────────────────────────────────────────────────────────────────────────────
enum EnrollStep { form, capturing, submitting, done, error }

class EnrollProvider extends ChangeNotifier {
  // Form fields
  String name = '';
  String srn  = '';

  // Angle guide definitions
  static const List<Map<String, String>> angles = [
    {'emoji': '😐', 'label': 'Front',       'hint': 'Look straight ahead'},
    {'emoji': '◀️', 'label': 'Left',        'hint': 'Turn slightly left'},
    {'emoji': '▶️', 'label': 'Right',       'hint': 'Turn slightly right'},
    {'emoji': '⬆️', 'label': 'Tilt Up',    'hint': 'Look slightly up'},
    {'emoji': '⬇️', 'label': 'Tilt Down',  'hint': 'Look slightly down'},
  ];

  EnrollStep  step          = EnrollStep.form;
  int         currentAngle  = 0;
  int         countdown     = 3;
  bool        isFlashing    = false;
  List<String> capturedFrames = [];
  Timer?      _countdownTimer;
  String?     errorMessage;
  String?     successMessage;
  List<EnrolledUser> users = [];
  bool        loadingUsers = false;

  // ─── Camera ────────────────────────────────────────────────────────────
  final CameraService cameraService = CameraService();

  Future<void> initCamera() async {
    await cameraService.init();
    notifyListeners();
  }

  // ─── Start capture flow ────────────────────────────────────────────────
  void startCapture() {
    if (name.trim().isEmpty || srn.trim().isEmpty) return;
    step         = EnrollStep.capturing;
    currentAngle = 0;
    capturedFrames.clear();
    notifyListeners();
    _startCountdown();
  }

  void _startCountdown() {
    countdown = 3;
    notifyListeners();
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (countdown > 1) {
        countdown--;
        notifyListeners();
      } else {
        t.cancel();
        await _captureFrame();
      }
    });
  }

  Future<void> _captureFrame() async {
    // Flash effect
    isFlashing = true;
    notifyListeners();
    await Future.delayed(const Duration(milliseconds: 120));
    isFlashing = false;

    final b64 = await cameraService.captureBase64();
    if (b64 != null) capturedFrames.add(b64);

    notifyListeners();

    if (currentAngle < angles.length - 1) {
      currentAngle++;
      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 600));
      _startCountdown();
    } else {
      await _submit();
    }
  }

  // ─── Submit to API ─────────────────────────────────────────────────────
  Future<void> _submit() async {
    step = EnrollStep.submitting;
    notifyListeners();

    final result = await ApiService.enroll(
      name: name.trim(),
      srn: srn.trim(),
      frames: capturedFrames,
    );

    if (result.success) {
      step = EnrollStep.done;
      successMessage = result.message ?? 'Enrolled successfully!';
      await fetchUsers();
    } else {
      step = EnrollStep.error;
      errorMessage = result.error ?? 'Enrollment failed.';
    }
    notifyListeners();
  }

  // ─── Fetch enrolled users ──────────────────────────────────────────────
  Future<void> fetchUsers() async {
    loadingUsers = true;
    notifyListeners();
    users = await ApiService.getUsers();
    loadingUsers = false;
    notifyListeners();
  }

  // ─── Delete user ───────────────────────────────────────────────────────
  Future<bool> deleteUser(String srn) async {
    final ok = await ApiService.deleteUser(srn);
    if (ok) await fetchUsers();
    return ok;
  }

  // ─── Reset ─────────────────────────────────────────────────────────────
  void reset() {
    step = EnrollStep.form;
    currentAngle = 0;
    capturedFrames.clear();
    countdown = 3;
    errorMessage = null;
    successMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    cameraService.dispose();
    super.dispose();
  }
}

// ────────────────────────────────────────────────────────────────────────────
// VERIFICATION PROVIDER
// ────────────────────────────────────────────────────────────────────────────
enum VerifyState { idle, scanning, match, noMatch, error }

class VerifyProvider extends ChangeNotifier {
  VerifyState state       = VerifyState.idle;
  VerifyResult? lastResult;
  bool  isActive          = false;
  int   enrolledCount     = 0;
  Timer? _verifyTimer;

  final CameraService cameraService = CameraService();

  Future<void> initCamera() async {
    await cameraService.init();
    notifyListeners();
  }

  // ─── Toggle scanning ──────────────────────────────────────────────────
  void startScanning() {
    isActive = true;
    state    = VerifyState.scanning;
    notifyListeners();
    _verifyTimer = Timer.periodic(
      const Duration(milliseconds: 1500),
      (_) => _doVerify(),
    );
  }

  void stopScanning() {
    isActive = false;
    state    = VerifyState.idle;
    _verifyTimer?.cancel();
    notifyListeners();
  }

  Future<void> _doVerify() async {
    final b64 = await cameraService.captureBase64();
    if (b64 == null || !isActive) return;

    final result = await ApiService.verify(b64);
    if (!isActive) return;

    lastResult = result;
    if (result.error != null && !result.error!.contains('No face')) {
      state = VerifyState.error;
    } else if (result.matched) {
      state = VerifyState.match;
    } else {
      state = VerifyState.noMatch;
    }
    notifyListeners();
  }

  // ─── Load enrolled count ──────────────────────────────────────────────
  Future<void> loadEnrolledCount() async {
    final list = await ApiService.getUsers();
    enrolledCount = list.length;
    notifyListeners();
  }

  @override
  void dispose() {
    _verifyTimer?.cancel();
    cameraService.dispose();
    super.dispose();
  }
}

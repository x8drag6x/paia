import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/app_user.dart';
import '../models/session_credential.dart';
import '../services/api_client.dart';
import '../services/ble_advertiser.dart';
import 'login_screen.dart';

class TeacherScreen extends StatefulWidget {
  const TeacherScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<TeacherScreen> createState() => _TeacherScreenState();
}

class _TeacherScreenState extends State<TeacherScreen> {
  String? _sessionId;
  SessionCredential? _credential;
  Timer? _refreshTimer;
  Timer? _clockTimer;
  bool _busy = false;
  bool _advertising = false;
  String _status = 'برای شروع کلاس، دکمه زیر را بزن.';
  String? _error;
  List<Map<String, dynamic>> _attendanceRecords = [];
  DateTime _now = DateTime.now();

  Future<void> _startSession() async {
    setState(() {
      _busy = true;
      _error = null;
      _status = 'در حال ایجاد جلسه...';
    });

    try {
      final sessionId = await ApiClient.instance.startSession();
      _sessionId = sessionId;
      await _refreshCredential();

      _refreshTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _refreshCredentialSilently(),
      );
      _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _now = DateTime.now());
      });

      if (mounted) {
        setState(() {
          _status = 'جلسه فعال است؛ QR و BLE در حال پخش هستند.';
        });
      }
    } catch (error) {
      _error = error.toString();
      _status = 'شروع جلسه ناموفق بود.';
      await BleAdvertiser.instance.stop();
      final failedSessionId = _sessionId;
      if (failedSessionId != null) {
        try {
          await ApiClient.instance.stopSession(failedSessionId);
        } catch (_) {}
      }
      _sessionId = null;
      _credential = null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refreshCredentialSilently() async {
    try {
      await _refreshCredential();
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _status = 'دریافت کد جدید از سرور ناموفق بود.';
        });
      }
    }
  }

  Future<void> _refreshCredential() async {
    final sessionId = _sessionId;
    if (sessionId == null) return;

    final credential = await ApiClient.instance.getCredential(sessionId);
    final oldCode = _credential?.beaconCode;

    if (oldCode != credential.beaconCode) {
      await BleAdvertiser.instance.stop();
      await BleAdvertiser.instance.start(credential.beaconCode);
      _advertising = true;
    }

    if (mounted) {
      setState(() {
        _credential = credential;
        _error = null;
      });
    }
  }

  Future<void> _loadAttendance() async {
    final sessionId = _sessionId;
    if (sessionId == null) return;

    try {
      final records = await ApiClient.instance.getAttendance(sessionId);
      if (mounted) setState(() => _attendanceRecords = records);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _stopSession() async {
    final sessionId = _sessionId;
    _refreshTimer?.cancel();
    _clockTimer?.cancel();

    setState(() {
      _busy = true;
      _status = 'در حال پایان دادن به جلسه...';
    });

    try {
      await BleAdvertiser.instance.stop();
      _advertising = false;
      if (sessionId != null) {
        await ApiClient.instance.stopSession(sessionId);
      }
    } catch (error) {
      _error = error.toString();
    }

    if (mounted) {
      setState(() {
        _sessionId = null;
        _credential = null;
        _attendanceRecords = [];
        _status = 'جلسه پایان یافت.';
        _busy = false;
      });
    }
  }

  Future<void> _logout() async {
    if (_sessionId != null) await _stopSession();
    ApiClient.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _clockTimer?.cancel();
    BleAdvertiser.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _credential == null
        ? 0
        : _credential!.expiresAt.difference(_now).inSeconds.clamp(0, 999);

    return Scaffold(
      appBar: AppBar(
        title: const Text('پنل استاد'),
        actions: [
          IconButton(
            tooltip: 'خروج',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _InfoCard(
            icon: Icons.person,
            title: 'سلام ${widget.user.displayName}',
            subtitle: 'حساب استاد آزمایشی',
          ),
          const SizedBox(height: 12),
          _InfoCard(
            icon: _advertising ? Icons.bluetooth_connected : Icons.bluetooth,
            title: _advertising ? 'BLE در حال پخش' : 'BLE غیرفعال',
            subtitle: 'ارسال Broadcast؛ بدون Pair یا اتصال جداگانه',
            iconColor: _advertising ? Colors.green : Colors.blueGrey,
          ),
          const SizedBox(height: 16),
          if (_sessionId == null)
            ElevatedButton.icon(
              onPressed: _busy ? null : _startSession,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('شروع حضور و غیاب'),
            )
          else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const Text(
                      'QR کد جلسه فعال',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 14),
                    if (_credential != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: QrImageView(
                          data: _credential!.qrPayload,
                          size: 230,
                          version: QrVersions.auto,
                        ),
                      )
                    else
                      const CircularProgressIndicator(),
                    const SizedBox(height: 14),
                    Text(
                      'اعتبار کد فعلی: $remaining ثانیه',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _credential == null
                          ? 'در انتظار دریافت کد از سرور...'
                          : 'شناسه موقت BLE: در حال پخش (در QR قرار ندارد)',
                      style: const TextStyle(fontFamily: 'monospace'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'QR و کد BLE جداگانه و دوره‌ای عوض می‌شوند. کد BLE داخل QR قرار نمی‌گیرد و باید از بلوتوث دریافت شود.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _stopSession,
              icon: const Icon(Icons.stop_circle_outlined),
              label: const Text('پایان حضور و غیاب'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _loadAttendance,
              icon: const Icon(Icons.refresh),
              label: const Text('به‌روزرسانی فهرست حاضران'),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'حاضران ثبت‌شده: ${_attendanceRecords.length}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    if (_attendanceRecords.isEmpty)
                      const Text('هنوز حضوری ثبت نشده است.')
                    else
                      ..._attendanceRecords.map((record) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.check_circle, color: Colors.green),
                            title: Text(record['studentName'] as String? ?? 'دانشجو'),
                            subtitle: Text(record['registeredAt'] as String? ?? ''),
                          )),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          _InfoCard(
            icon: Icons.info_outline,
            title: _status,
            subtitle: _error ?? 'جلسه و کدهای موقت توسط سرور آزمایشی مدیریت می‌شوند.',
            iconColor: _error == null ? Colors.blueGrey : Colors.red,
          ),
          if (_busy) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: 18),
          const Text(
            'این صفحه برای نمایش QR روی مانیتور ویندوز یا گوشی استاد مناسب است.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icon, color: iconColor, size: 28),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(subtitle),
        ),
      ),
    );
  }
}

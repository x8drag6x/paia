import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/session_credential.dart';
import '../services/api_client.dart';
import '../services/ble_scanner.dart';
import 'login_screen.dart';
import 'qr_scanner_screen.dart';

class StudentScreen extends StatefulWidget {
  const StudentScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends State<StudentScreen> {
  bool _busy = false;
  String _status = 'برای ثبت حضور، دکمه زیر را بزن.';
  String? _error;
  int? _rssi;

  Future<void> _markAttendance() async {
    setState(() {
      _busy = true;
      _error = null;
      _rssi = null;
      _status = 'دوربین را برای اسکن QR آماده می‌کنیم...';
    });

    try {
      final rawQr = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => const QrScannerScreen()),
      );
      if (rawQr == null) {
        _setStatus('اسکن QR لغو شد.');
        return;
      }

      final session = ScannedSession.fromRawQr(rawQr);
      if (mounted) {
        setState(() => _status = 'QR دریافت شد؛ در حال جست‌وجوی BLE استاد...');
      }

      final detection = await BleScanner.instance.waitForBeacon(
        timeout: const Duration(seconds: 15),
      );

      if (mounted) {
        setState(() {
          _status = 'BLE شناسایی شد؛ در حال بررسی اطلاعات با سرور...';
          _rssi = detection.rssi;
        });
      }

      await ApiClient.instance.submitAttendance(session, detection.beaconCode);

      if (mounted) {
        setState(() {
          _status = 'حضور با موفقیت ثبت شد.';
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _status = 'ثبت حضور انجام نشد.';
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _setStatus(String value) {
    if (mounted) setState(() => _status = value);
  }

  Future<void> _logout() async {
    ApiClient.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('پنل دانشجو'),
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
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: const CircleAvatar(child: Icon(Icons.school_outlined)),
              title: Text(
                'سلام ${widget.user.displayName}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text('حساب دانشجوی آزمایشی'),
            ),
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.fact_check_outlined, size: 46),
                  const SizedBox(height: 12),
                  const Text(
                    'ثبت حضور در کلاس',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ابتدا QR استاد را اسکن کن؛ سپس برنامه کد BLE را جداگانه دریافت می‌کند و سرور تطبیق هر دو را بررسی می‌کند.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : _markAttendance,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('اسکن QR و بررسی BLE'),
                  ),
                  if (_busy) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'وضعیت',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(_status),
                  if (_rssi != null) ...[
                    const SizedBox(height: 6),
                    Text('قدرت سیگنال دریافتی: $_rssi dBm'),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'برای تست، دانشجو باید به همان محیطی نزدیک باشد که گوشی استاد سیگنال BLE را پخش می‌کند.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

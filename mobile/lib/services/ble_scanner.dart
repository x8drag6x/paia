import 'dart:async';

import 'package:flutter_ble_central/flutter_ble_central.dart';

import '../config/app_config.dart';

class BleDetection {
  const BleDetection({required this.beaconCode, required this.rssi});

  final String beaconCode;
  final int rssi;
}

class BleScanner {
  BleScanner._();

  static final BleScanner instance = BleScanner._();
  final FlutterBleCentral _central = FlutterBleCentral();

  Future<List<BleDetection>> findBeacons({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (!await _central.isSupported) {
      throw Exception('این دستگاه از BLE Scanning پشتیبانی نمی‌کند.');
    }

    var state = await _central.hasPermission();
    if (state == CentralBluetoothState.denied) {
      state = await _central.requestPermission();
    }

    if (state == CentralBluetoothState.permanentlyDenied) {
      await _central.openAppSettings();
      throw Exception('مجوز اسکن بلوتوث از تنظیمات برنامه فعال نشده است.');
    }

    if (state == CentralBluetoothState.turnedOff) {
      final enabled = await _central.enableBluetooth();
      if (!enabled) {
        throw Exception('بلوتوث گوشی دانشجو خاموش است.');
      }
      state = await _central.hasPermission();
    }

    if (state != CentralBluetoothState.granted &&
        state != CentralBluetoothState.ready) {
      throw Exception('مجوز یا وضعیت اسکن بلوتوث آماده نیست: $state');
    }

    final detections = <String, BleDetection>{};
    StreamSubscription<ScanResult>? subscription;

    try {
      subscription = _central.onScanResult.listen((result) {
        final data = result.scanRecord
            ?.manufacturerSpecificData?[AppConfig.manufacturerId];
        if (data == null || data.length < 8) return;

        if (data[0] != AppConfig.marker[0] ||
            data[1] != AppConfig.marker[1]) {
          return;
        }

        final code = data
            .skip(2)
            .take(6)
            .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
            .join()
            .toUpperCase();

        detections[code] = BleDetection(beaconCode: code, rssi: result.rssi ?? -127);
      });

      final startState = await _central.start();
      if (startState != CentralBluetoothState.granted &&
          startState != CentralBluetoothState.ready) {
        throw Exception('شروع اسکن BLE ناموفق بود: $startState');
      }

      await Future<void>.delayed(timeout);
      if (detections.isEmpty) {
        throw TimeoutException(
          'سیگنال BLE اپ حضور و غیاب پیدا نشد. بلوتوث را روشن کن و نزدیک استاد شو.',
        );
      }
      return detections.values.toList()..sort((a, b) => b.rssi.compareTo(a.rssi));
    } finally {
      await _central.stop();
      await subscription?.cancel();
    }
  }
}

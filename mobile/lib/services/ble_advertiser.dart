import 'dart:typed_data';

import 'package:flutter_ble_peripheral/flutter_ble_peripheral.dart';

import '../config/app_config.dart';

class BleAdvertiser {
  BleAdvertiser._();

  static final BleAdvertiser instance = BleAdvertiser._();
  final FlutterBlePeripheral _peripheral = FlutterBlePeripheral();

  Future<void> start(String beaconCode) async {
    if (!await _peripheral.isSupported) {
      throw Exception('این دستگاه از BLE Advertising پشتیبانی نمی‌کند.');
    }

    var state = await _peripheral.hasPermission();
    if (state == PeripheralBluetoothState.denied) {
      state = await _peripheral.requestPermission();
    }

    if (state == PeripheralBluetoothState.permanentlyDenied) {
      await _peripheral.openAppSettings();
      throw Exception('مجوز بلوتوث از تنظیمات برنامه فعال نشده است.');
    }

    if (state == PeripheralBluetoothState.turnedOff) {
      final enabled = await _peripheral.enableBluetooth();
      if (!enabled) {
        throw Exception('بلوتوث روشن نیست. آن را روشن کن و دوباره تلاش کن.');
      }
      state = await _peripheral.hasPermission();
    }

    if (state != PeripheralBluetoothState.granted &&
        state != PeripheralBluetoothState.ready) {
      throw Exception('مجوز یا وضعیت بلوتوث آماده نیست: $state');
    }

    final data = <int>[...AppConfig.marker, ..._hexToBytes(beaconCode)];
    final result = await _peripheral.start(
      advertiseData: AdvertiseDataCore(
        manufacturerId: AppConfig.manufacturerId,
        manufacturerData: Uint8List.fromList(data),
      ),
    );

    if (result != PeripheralBluetoothState.granted &&
        result != PeripheralBluetoothState.ready) {
      throw Exception('شروع پخش BLE ناموفق بود: $result');
    }
  }

  Future<void> stop() async {
    await _peripheral.stop();
  }

  Uint8List _hexToBytes(String value) {
    if (value.length != 12 ||
        !RegExp(r'^[0-9a-fA-F]{12}$').hasMatch(value)) {
      throw const FormatException('کد BLE قالب درستی ندارد.');
    }

    final bytes = <int>[];
    for (var i = 0; i < value.length; i += 2) {
      bytes.add(int.parse(value.substring(i, i + 2), radix: 16));
    }
    return Uint8List.fromList(bytes);
  }
}

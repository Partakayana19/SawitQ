import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';

import 'thermal_printer_service.dart';

ThermalPrinterService createThermalPrinterService() =>
    _ClassicBluetoothThermalPrinterService();

class _ClassicBluetoothThermalPrinterService implements ThermalPrinterService {
  final FlutterClassicBluetooth _bluetooth = FlutterClassicBluetooth();

  @override
  Future<bool> isSupported() => _bluetooth.isSupported();

  @override
  Future<List<ThermalPrinterDevice>> getPairedDevices() async {
    await _ensurePermission({BtcPermission.connect});
    final devices = await _bluetooth.getPairedDevices();
    return devices
        .map(
          (device) => ThermalPrinterDevice(
            address: device.address,
            name: device.displayName,
          ),
        )
        .toList();
  }

  @override
  Future<List<ThermalPrinterDevice>> scan({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    await _ensurePermission({BtcPermission.scan, BtcPermission.connect});
    final devices = await _bluetooth.scan(timeout: timeout);
    return devices
        .map(
          (device) => ThermalPrinterDevice(
            address: device.address,
            name: device.displayName,
          ),
        )
        .toList();
  }

  @override
  Future<void> testConnection({required String address}) async {
    await _ensurePermission({BtcPermission.connect});
    final connection = await _bluetooth.connect(
      address: address,
      timeout: const Duration(seconds: 15),
    );
    try {
      await connection.finish();
    } finally {
      connection.dispose();
    }
  }

  @override
  Future<void> printBytes({
    required String address,
    required List<int> bytes,
  }) async {
    await _ensurePermission({BtcPermission.connect});
    final connection = await _bluetooth.connect(
      address: address,
      timeout: const Duration(seconds: 15),
    );
    try {
      await connection.output.writeBytes(bytes);
      await connection.output.allSent;
      await connection.finish();
    } catch (_) {
      await connection.close();
      rethrow;
    } finally {
      connection.dispose();
    }
  }

  Future<void> _ensurePermission(Set<BtcPermission> permissions) async {
    final status = await _bluetooth.checkPermissions(permissions: permissions);
    if (status == BtcPermissionStatus.denied) {
      final requested = await _bluetooth.requestPermissions(
        permissions: permissions,
      );
      if (requested == BtcPermissionStatus.denied ||
          requested == BtcPermissionStatus.permanentlyDenied) {
        throw StateError(
          'Izin Bluetooth belum diberikan. Aktifkan izin dari pengaturan aplikasi.',
        );
      }
    } else if (status == BtcPermissionStatus.permanentlyDenied) {
      throw StateError(
        'Izin Bluetooth ditolak permanen. Aktifkan izin dari pengaturan aplikasi.',
      );
    }
  }
}

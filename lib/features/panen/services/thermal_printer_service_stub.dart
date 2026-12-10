import 'thermal_printer_service.dart';

ThermalPrinterService createThermalPrinterService() =>
    const _UnsupportedThermalPrinterService();

class _UnsupportedThermalPrinterService implements ThermalPrinterService {
  const _UnsupportedThermalPrinterService();

  @override
  Future<List<ThermalPrinterDevice>> getPairedDevices() async => const [];

  @override
  Future<bool> isSupported() async => false;

  @override
  Future<List<ThermalPrinterDevice>> scan({
    Duration timeout = const Duration(seconds: 8),
  }) async => const [];

  @override
  Future<void> testConnection({required String address}) async {
    throw UnsupportedError(
      'Printer Bluetooth Classic tidak tersedia pada platform ini.',
    );
  }

  @override
  Future<void> printBytes({
    required String address,
    required List<int> bytes,
  }) async {
    throw UnsupportedError(
      'Printer Bluetooth Classic tidak tersedia pada platform ini.',
    );
  }
}

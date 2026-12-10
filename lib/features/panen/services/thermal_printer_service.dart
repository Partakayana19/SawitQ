import 'thermal_printer_service_stub.dart'
    if (dart.library.io) 'thermal_printer_service_io.dart'
    as platform;

class ThermalPrinterDevice {
  const ThermalPrinterDevice({required this.address, required this.name});

  final String address;
  final String name;
}

abstract interface class ThermalPrinterService {
  Future<bool> isSupported();
  Future<List<ThermalPrinterDevice>> getPairedDevices();
  Future<List<ThermalPrinterDevice>> scan({
    Duration timeout = const Duration(seconds: 8),
  });
  Future<void> testConnection({required String address});
  Future<void> printBytes({required String address, required List<int> bytes});
}

ThermalPrinterService createThermalPrinterService() =>
    platform.createThermalPrinterService();

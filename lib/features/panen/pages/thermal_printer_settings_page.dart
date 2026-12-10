import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/thermal_printer_service.dart';

class ThermalPrinterSettingsPage extends StatefulWidget {
  const ThermalPrinterSettingsPage({super.key});

  static const printerAddressKey = 'harvest_printer_address';
  static const printerNameKey = 'harvest_printer_name';
  static const paperWidthKey = 'harvest_printer_paper_width';
  static const feedLinesKey = 'harvest_printer_feed_lines';
  static const cutPaperKey = 'harvest_printer_cut_paper';

  @override
  State<ThermalPrinterSettingsPage> createState() =>
      _ThermalPrinterSettingsPageState();
}

class _ThermalPrinterSettingsPageState
    extends State<ThermalPrinterSettingsPage> {
  final ThermalPrinterService _printer = createThermalPrinterService();
  List<ThermalPrinterDevice> _devices = const [];
  String? _selectedAddress;
  String? _selectedName;
  int _paperWidth = 58;
  int _feedLines = 3;
  bool _cutPaper = true;
  bool _loading = true;
  bool _scanning = false;
  bool _testingConnection = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _selectedAddress = prefs.getString(
        ThermalPrinterSettingsPage.printerAddressKey,
      );
      _selectedName = prefs.getString(
        ThermalPrinterSettingsPage.printerNameKey,
      );
      _paperWidth =
          prefs.getInt(ThermalPrinterSettingsPage.paperWidthKey) ?? 58;
      _feedLines = prefs.getInt(ThermalPrinterSettingsPage.feedLinesKey) ?? 3;
      _cutPaper = prefs.getBool(ThermalPrinterSettingsPage.cutPaperKey) ?? true;
      _loading = false;
    });
    await _loadPairedDevices();
  }

  Future<void> _loadPairedDevices() async {
    try {
      final devices = await _printer.getPairedDevices();
      if (!mounted) return;
      setState(() {
        _devices = _mergeDevices(_devices, devices);
        _message = devices.isEmpty
            ? 'Belum ada perangkat yang dipasangkan. Pasangkan printer di pengaturan Bluetooth perangkat terlebih dahulu.'
            : null;
      });
    } catch (error) {
      if (mounted) setState(() => _message = '$error');
    }
  }

  List<ThermalPrinterDevice> _mergeDevices(
    List<ThermalPrinterDevice> existing,
    List<ThermalPrinterDevice> incoming,
  ) {
    final byAddress = <String, ThermalPrinterDevice>{
      for (final device in existing) device.address: device,
      for (final device in incoming) device.address: device,
    };
    return byAddress.values.toList()
      ..sort((left, right) => left.name.compareTo(right.name));
  }

  Future<void> _scan() async {
    setState(() {
      _scanning = true;
      _message = null;
    });
    try {
      final found = await _printer.scan();
      if (!mounted) return;
      setState(() {
        _devices = _mergeDevices(_devices, found);
        _message = found.isEmpty
            ? 'Tidak ditemukan. Pastikan printer menyala dan mode pairing aktif.'
            : '${found.length} perangkat ditemukan. Pilih printer untuk menyimpan.';
      });
    } catch (error) {
      if (mounted) setState(() => _message = '$error');
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _select(ThermalPrinterDevice device) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      ThermalPrinterSettingsPage.printerAddressKey,
      device.address,
    );
    await prefs.setString(
      ThermalPrinterSettingsPage.printerNameKey,
      device.name,
    );
    if (!mounted) return;
    setState(() {
      _selectedAddress = device.address;
      _selectedName = device.name;
    });
  }

  Future<void> _savePaperSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(ThermalPrinterSettingsPage.paperWidthKey, _paperWidth);
    await prefs.setInt(ThermalPrinterSettingsPage.feedLinesKey, _feedLines);
    await prefs.setBool(ThermalPrinterSettingsPage.cutPaperKey, _cutPaper);
  }

  Future<void> _testConnection() async {
    final address = _selectedAddress;
    if (address == null) return;
    setState(() {
      _testingConnection = true;
      _message = null;
    });
    try {
      await _printer.testConnection(address: address);
      if (mounted) setState(() => _message = 'Koneksi printer berhasil.');
    } catch (error) {
      if (mounted) setState(() => _message = 'Koneksi gagal: $error');
    } finally {
      if (mounted) setState(() => _testingConnection = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pengaturan')),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const _PrinterNotice(),
              const SizedBox(height: 18),
              Text(
                'Printer Bluetooth',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Pilih perangkat dan uji koneksi printer thermal.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.print_outlined),
                  title: Text(_selectedName ?? 'Belum memilih printer'),
                  subtitle: Text(
                    _selectedAddress ?? 'Pilih perangkat di bawah',
                  ),
                  trailing: _selectedAddress == null
                      ? null
                      : const Icon(Icons.check_circle, color: Colors.green),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _selectedAddress == null || _testingConnection
                      ? null
                      : _testConnection,
                  icon: _testingConnection
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.bluetooth_connected),
                  label: Text(
                    _testingConnection
                        ? 'Menguji koneksi...'
                        : 'Uji koneksi printer',
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _scanning ? null : _loadPairedDevices,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Perangkat dipasangkan'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _scanning ? null : _scan,
                      icon: _scanning
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.bluetooth_searching),
                      label: Text(_scanning ? 'Memindai...' : 'Pindai'),
                    ),
                  ),
                ],
              ),
              if (_message != null) ...[
                const SizedBox(height: 8),
                Text(_message!, style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: 8),
              for (final device in _devices)
                Card(
                  child: ListTile(
                    onTap: () => _select(device),
                    leading: Icon(
                      _selectedAddress == device.address
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: _selectedAddress == device.address
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    title: Text(device.name),
                    subtitle: Text(device.address),
                  ),
                ),
              const SizedBox(height: 20),
              Text(
                'Kertas thermal',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Atur lebar kertas, jarak feed, dan pemotongan otomatis.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Lebar kertas',
                  border: OutlineInputBorder(),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _paperWidth,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: 58, child: Text('58 mm')),
                      DropdownMenuItem(value: 80, child: Text('80 mm')),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _paperWidth = value);
                      _savePaperSettings();
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Jarak potong (baris kosong)',
                  border: OutlineInputBorder(),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _feedLines,
                    isExpanded: true,
                    items: [
                      for (var lines = 0; lines <= 8; lines++)
                        DropdownMenuItem(
                          value: lines,
                          child: Text('$lines baris'),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _feedLines = value);
                      _savePaperSettings();
                    },
                  ),
                ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Potong kertas otomatis'),
                subtitle: const Text(
                  'Hanya berfungsi jika printer mendukung cutter.',
                ),
                value: _cutPaper,
                onChanged: (value) {
                  setState(() => _cutPaper = value);
                  _savePaperSettings();
                },
              ),
            ],
          ),
  );
}

class _PrinterNotice extends StatelessWidget {
  const _PrinterNotice();

  @override
  Widget build(BuildContext context) => Card(
    color: const Color(0xFFEAF4E8),
    child: const Padding(
      padding: EdgeInsets.all(14),
      child: Text(
        'Dukungan cetak langsung memakai Bluetooth Classic (SPP/RFCOMM), bukan printer BLE saja. Pasangkan perangkat terlebih dahulu di pengaturan Bluetooth. Di web, gunakan cetak PDF; koneksi Bluetooth langsung tidak tersedia.',
      ),
    ),
  );
}

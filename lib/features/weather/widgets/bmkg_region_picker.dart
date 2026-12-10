import 'package:flutter/material.dart';

import '../../../theme/sawitq_theme.dart';
import '../data/indonesia_region_service.dart';

class BmkgRegionPicker extends StatefulWidget {
  const BmkgRegionPicker({this.initialAdm4Code, super.key});

  final String? initialAdm4Code;

  static Future<BmkgRegionSelection?> show(
    BuildContext context, {
    String? initialAdm4Code,
  }) => showModalBottomSheet<BmkgRegionSelection>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => BmkgRegionPicker(initialAdm4Code: initialAdm4Code),
  );

  @override
  State<BmkgRegionPicker> createState() => _BmkgRegionPickerState();
}

class _BmkgRegionPickerState extends State<BmkgRegionPicker> {
  late final IndonesiaRegionService _service;
  late Future<List<IndonesiaRegion>> _provinces;
  Future<List<IndonesiaRegion>>? _regencies;
  Future<List<IndonesiaRegion>>? _districts;
  Future<List<IndonesiaRegion>>? _villages;
  IndonesiaRegion? _province;
  IndonesiaRegion? _regency;
  IndonesiaRegion? _district;
  IndonesiaRegion? _village;
  BmkgRegionSelection? _initialSelection;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _service = IndonesiaRegionService();
    _provinces = _service.fetchProvinces();
    final code = widget.initialAdm4Code;
    if (code != null && code.isNotEmpty) {
      _loadInitial(code);
    }
  }

  Future<void> _loadInitial(String code) async {
    try {
      final selection = await _service.fetchVillageDetail(code);
      final regencies = await _service.fetchRegencies(selection.province.id);
      final regency = regencies.where(
        (item) => item.id == selection.regency.id,
      );
      final districts = await _service.fetchDistricts(selection.regency.id);
      final district = districts.where(
        (item) => item.id == selection.district.id,
      );
      final villages = await _service.fetchVillages(selection.district.id);
      final village = villages.where((item) => item.id == selection.village.id);
      if (regency.isEmpty || district.isEmpty || village.isEmpty) {
        throw const FormatException('Hierarki wilayah tersimpan tidak cocok.');
      }
      if (!mounted) return;
      setState(() {
        _initialSelection = selection;
        _province = selection.province;
        _regency = regency.first;
        _district = district.first;
        _village = village.first;
        _regencies = Future.value(regencies);
        _districts = Future.value(districts);
        _villages = Future.value(villages);
      });
    } catch (error) {
      // A stale saved code can still be replaced by selecting a new location.
      if (mounted) setState(() => _loadError = error);
    }
  }

  @override
  void dispose() {
    _service.close();
    super.dispose();
  }

  Future<void> _selectProvince() async {
    final list = await _loadList(_provinces);
    if (list == null || !mounted) return;
    final selected = await _chooseRegion('Pilih provinsi', list);
    if (selected == null || !mounted) return;
    setState(() {
      _province = selected;
      _regency = null;
      _district = null;
      _village = null;
      _districts = null;
      _villages = null;
      _regencies = _service.fetchRegencies(selected.id);
      _loadError = null;
    });
  }

  Future<void> _selectRegency() async {
    final source = _regencies;
    if (source == null) return;
    final list = await _loadList(source);
    if (list == null || !mounted) return;
    final selected = await _chooseRegion('Pilih kabupaten/kota', list);
    if (selected == null || !mounted) return;
    setState(() {
      _regency = selected;
      _district = null;
      _village = null;
      _villages = null;
      _districts = _service.fetchDistricts(selected.id);
      _loadError = null;
    });
  }

  Future<void> _selectDistrict() async {
    final source = _districts;
    if (source == null) return;
    final list = await _loadList(source);
    if (list == null || !mounted) return;
    final selected = await _chooseRegion('Pilih kecamatan', list);
    if (selected == null || !mounted) return;
    setState(() {
      _district = selected;
      _village = null;
      _villages = _service.fetchVillages(selected.id);
      _loadError = null;
    });
  }

  Future<void> _selectVillage() async {
    final source = _villages;
    if (source == null) return;
    final list = await _loadList(source);
    if (list == null || !mounted) return;
    final selected = await _chooseRegion('Pilih desa/kelurahan', list);
    if (selected == null || !mounted) return;
    final province = _province;
    final regency = _regency;
    final district = _district;
    if (province == null || regency == null || district == null) return;
    setState(() => _village = selected);
  }

  Future<List<IndonesiaRegion>?> _loadList(
    Future<List<IndonesiaRegion>> future,
  ) async {
    setState(() => _loadError = null);
    try {
      return await future;
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
      return null;
    }
  }

  Future<IndonesiaRegion?> _chooseRegion(
    String title,
    List<IndonesiaRegion> regions,
  ) => showModalBottomSheet<IndonesiaRegion>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _RegionSearchSheet(title: title, regions: regions),
  );

  void _confirm() {
    final province = _province;
    final regency = _regency;
    final district = _district;
    final village = _village;
    if (province == null ||
        regency == null ||
        district == null ||
        village == null) {
      return;
    }
    Navigator.pop(
      context,
      BmkgRegionSelection(
        province: province,
        regency: regency,
        district: district,
        village: village,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final canChooseRegency = _province != null;
    final canChooseDistrict = _regency != null;
    final canChooseVillage = _district != null;
    final selectionReady =
        _province != null &&
        _regency != null &&
        _district != null &&
        _village != null;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .88,
          ),
          decoration: const BoxDecoration(
            color: SawitQColors.canvas,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: SawitQColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(21, 17, 12, 12),
                child: Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: SawitQColors.paleGreen,
                      child: Icon(
                        Icons.map_outlined,
                        color: SawitQColors.forest,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pilih lokasi kebun',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Pilih sampai desa/kelurahan',
                            style: TextStyle(
                              color: SawitQColors.mutedText,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: FutureBuilder<List<IndonesiaRegion>>(
                  future: _provinces,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        _province == null) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError && _province == null) {
                      return _RegionLoadError(
                        onRetry: () => setState(
                          () => _provinces = _service.fetchProvinces(),
                        ),
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 2, 20, 22),
                      children: [
                        if (_initialSelection != null && _province == null)
                          _SavedLocationCard(selection: _initialSelection!),
                        _RegionStepButton(
                          step: '1',
                          title: 'Provinsi',
                          value: _province?.name,
                          onTap: _selectProvince,
                        ),
                        _RegionStepButton(
                          step: '2',
                          title: 'Kabupaten / Kota',
                          value: _regency?.name,
                          enabled: canChooseRegency,
                          onTap: _selectRegency,
                        ),
                        _RegionStepButton(
                          step: '3',
                          title: 'Kecamatan',
                          value: _district?.name,
                          enabled: canChooseDistrict,
                          onTap: _selectDistrict,
                        ),
                        _RegionStepButton(
                          step: '4',
                          title: 'Desa / Kelurahan',
                          value: _village?.name,
                          enabled: canChooseVillage,
                          onTap: _selectVillage,
                        ),
                        if (_loadError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _loadError.toString(),
                            style: const TextStyle(
                              color: SawitQColors.orangeDark,
                              fontSize: 11,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: SawitQColors.paleGreen,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: const Text(
                            'Daftar nama mengikuti kode wilayah administrasi Indonesia. Kode desa terpilih dipakai untuk meminta prakiraan dari BMKG.',
                            style: TextStyle(
                              color: SawitQColors.forest,
                              fontSize: 10,
                              height: 1.45,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: selectionReady ? _confirm : null,
                            icon: const Icon(Icons.check_rounded),
                            label: const Text('Gunakan lokasi ini'),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RegionStepButton extends StatelessWidget {
  const _RegionStepButton({
    required this.step,
    required this.title,
    required this.value,
    required this.onTap,
    this.enabled = true,
  });

  final String step;
  final String title;
  final String? value;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Material(
      color: enabled ? Colors.white : const Color(0xFFF0F2EF),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(color: SawitQColors.border),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: value == null
                    ? SawitQColors.paleGreen
                    : SawitQColors.forest,
                child: Text(
                  step,
                  style: TextStyle(
                    color: value == null ? SawitQColors.forest : Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: SawitQColors.mutedText,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value ??
                          (enabled
                              ? 'Pilih $title'
                              : 'Pilih wilayah sebelumnya'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: enabled
                            ? SawitQColors.text
                            : SawitQColors.mutedText,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: enabled ? SawitQColors.forest : SawitQColors.mutedText,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SavedLocationCard extends StatelessWidget {
  const _SavedLocationCard({required this.selection});

  final BmkgRegionSelection selection;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 15),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: SawitQColors.paleGreen,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.check_circle_outline,
          color: SawitQColors.forest,
          size: 19,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            'Lokasi tersimpan: ${selection.label}',
            style: const TextStyle(
              color: SawitQColors.forest,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}

class _RegionSearchSheet extends StatefulWidget {
  const _RegionSearchSheet({required this.title, required this.regions});

  final String title;
  final List<IndonesiaRegion> regions;

  @override
  State<_RegionSearchSheet> createState() => _RegionSearchSheetState();
}

class _RegionSearchSheetState extends State<_RegionSearchSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = widget.regions
        .where(
          (region) =>
              region.name.toLowerCase().contains(_query.trim().toLowerCase()),
        )
        .toList();
    return SafeArea(
      child: Container(
        height: MediaQuery.sizeOf(context).height * .78,
        decoration: const BoxDecoration(
          color: SawitQColors.canvas,
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 19, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchController,
                    autofocus: true,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Cari berdasarkan nama',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Hapus pencarian',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: const BorderSide(
                          color: SawitQColors.border,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? const Center(child: Text('Wilayah tidak ditemukan.'))
                  : ListView.separated(
                      itemCount: results.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, indent: 20, endIndent: 20),
                      itemBuilder: (context, index) {
                        final region = results[index];
                        return ListTile(
                          title: Text(
                            region.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.pop(context, region),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegionLoadError extends StatelessWidget {
  const _RegionLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded, color: SawitQColors.mutedText),
          const SizedBox(height: 9),
          const Text(
            'Daftar wilayah belum dapat dimuat. Periksa koneksi internet.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}

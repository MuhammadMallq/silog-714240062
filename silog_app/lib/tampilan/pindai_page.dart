import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../data/preferensi.dart';
import '../data/stok_repository.dart';
import '../model/stok.dart';

class PindaiPage extends StatefulWidget {
  const PindaiPage({super.key});

  @override
  State<PindaiPage> createState() => _PindaiPageState();
}

class _PindaiPageState extends State<PindaiPage> {
  final MobileScannerController _kontrol = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final _repoStok = StokRepository.instance;
  final _pref = Preferensi();

  final List<String> _hasilPindai = [];
  final Map<String, Stok> _stokTerupdate = {};
  DateTime _terakhir = DateTime.fromMillisecondsSinceEpoch(0);
  String _gudangAktif = 'GD-BDG';

  @override
  void initState() {
    super.initState();
    _muatGudangAktif();
  }

  Future<void> _muatGudangAktif() async {
    final gudang = await _pref.ambilGudangTerakhir();
    if (!mounted) return;
    setState(() => _gudangAktif = gudang);
  }

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  Future<void> _toggleTorch() async {
    try {
      await _kontrol.toggleTorch();
    } on MobileScannerException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lampu kilat tidak tersedia: ${e.errorCode}')),
      );
    }
  }

  Future<void> _switchCamera() async {
    try {
      await _kontrol.switchCamera();
    } on MobileScannerException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengganti kamera: ${e.errorCode}')),
      );
    }
  }

  void _onDeteksi(BarcodeCapture capture) {
    final sekarang = DateTime.now();
    if (sekarang.difference(_terakhir) < const Duration(milliseconds: 800)) {
      return; // peredam pengulangan (debounce)
    }
    _terakhir = sekarang;

    for (final kode in capture.barcodes) {
      final nilai = kode.rawValue;
      if (nilai == null || _hasilPindai.contains(nilai)) continue;
      setState(() => _hasilPindai.insert(0, nilai));
      _tambahStokOtomatis(nilai);
    }
  }

  /// Modul 10 Tugas 1: Menambah 1 unit stok pada gudang aktif untuk kode terbaca
  Future<void> _tambahStokOtomatis(String nilai) async {
    try {
      final stok = await _repoStok.tambahSatuDariPindai(nilai, _gudangAktif);
      if (!mounted) return;
      setState(() => _stokTerupdate[nilai] = stok);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Kode terbaca: $nilai (+1 stok ${stok.kodeBarang} di $_gudangAktif, total: ${stok.jumlah})',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kode terbaca: $nilai (gagal perbarui stok: $e)')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pindai Kode Barang'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on),
            tooltip: 'Lampu Kilat',
            onPressed: _toggleTorch,
          ),
          IconButton(
            icon: const Icon(Icons.cameraswitch),
            tooltip: 'Ganti Kamera',
            onPressed: _switchCamera,
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 280,
            child: MobileScanner(
              controller: _kontrol,
              onDetect: _onDeteksi,
              errorBuilder: (context, error) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.videocam_off_outlined,
                        size: 48,
                        color: Colors.redAccent,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Kamera tidak dapat diakses.\n'
                        'Pastikan izin kamera telah diberikan pada browser.\n'
                        '(${error.errorCode.name})',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Barang terpindai: ${_hasilPindai.length}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Chip(
                  avatar: const Icon(Icons.warehouse_outlined, size: 16),
                  label: Text('Gudang: $_gudangAktif'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          Expanded(
            child: _hasilPindai.isEmpty
                ? const Center(
                    child: Text(
                      'Arahkan kamera ke kode QR atau barcode barang.\n'
                      'Setiap kode otomatis menambah +1 stok gudang aktif.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    itemCount: _hasilPindai.length,
                    itemBuilder: (context, i) {
                      final kode = _hasilPindai[i];
                      final stok = _stokTerupdate[kode];
                      final urutan = _hasilPindai.length - i;
                      final infoStok = stok == null
                          ? ''
                          : ' • Stok $_gudangAktif: ${stok.jumlah} unit';
                      return ListTile(
                        leading: const Icon(Icons.qr_code_2),
                        title: Text(kode),
                        subtitle: Text(
                          'Urutan bongkar muat ke-$urutan$infoStok',
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pop(context, _hasilPindai),
        icon: const Icon(Icons.check),
        label: const Text('Selesai'),
      ),
      bottomNavigationBar: const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(8),
          child: Text(
            'Muhammad Malik Nur - 714240062',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12),
          ),
        ),
      ),
    );
  }
}


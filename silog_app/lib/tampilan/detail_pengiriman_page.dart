import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../data/layanan_lokasi.dart';
import '../data/pengiriman_repository.dart';
import '../model/pengiriman.dart';
import 'peta_armada_page.dart';

class DetailPengirimanPage extends StatefulWidget {
  final Pengiriman pengiriman;

  const DetailPengirimanPage({
    super.key,
    required this.pengiriman,
  });

  @override
  State<DetailPengirimanPage> createState() => _DetailPengirimanPageState();
}

class _DetailPengirimanPageState extends State<DetailPengirimanPage> {
  final _layananLokasi = LayananLokasi();
  final _picker = ImagePicker();
  bool _sedangCatatLokasi = false;
  bool _sedangAmbilFoto = false;

  void _tampilkanDialogKonfirmasi(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Konfirmasi Hapus'),
          content: Text(
            'Apakah Anda yakin ingin menghapus data pengiriman resi ${widget.pengiriman.resi}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () {
                Navigator.pop(dialogContext); // 1. Tutup AlertDialog
                Navigator.pop(context, widget.pengiriman.resi); // 2. Kembalikan resi ke halaman daftar
              },
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
  }

  /// Modul 10 Tugas 2: Mengubah status menjadi Diterima sambil mencatat koordinat lokasi
  Future<void> _tandaiDiterima() async {
    setState(() => _sedangCatatLokasi = true);
    try {
      final pos = await _layananLokasi.posisiSekarang();
      if (!mounted) return;
      setState(() {
        widget.pengiriman.catatDiterima(
          latitude: pos.latitude,
          longitude: pos.longitude,
          ketelitian: pos.accuracy,
        );
        _sedangCatatLokasi = false;
      });
      await PengirimanRepository.instance.simpan(widget.pengiriman);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status Diterima tercatat di ${pos.latitude.toStringAsFixed(5)}, '
            '${pos.longitude.toStringAsFixed(5)} (±${pos.accuracy.toStringAsFixed(0)} m)',
          ),
        ),
      );
    } on LokasiDitolak catch (e) {
      if (!mounted) return;
      setState(() => _sedangCatatLokasi = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.pesan)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _sedangCatatLokasi = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mencatat koordinat: $e')),
      );
    }
  }

  /// Modul 10 Tugas 3: Mengambil foto bukti serah terima menggunakan image_picker
  Future<void> _ambilFoto(ImageSource sumber) async {
    setState(() => _sedangAmbilFoto = true);
    try {
      final XFile? berkas = await _picker.pickImage(
        source: sumber,
        imageQuality: 80,
        maxWidth: 1280,
      );
      if (berkas == null) {
        if (mounted) setState(() => _sedangAmbilFoto = false);
        return;
      }
      final bytes = await berkas.readAsBytes();
      if (!mounted) return;
      setState(() {
        widget.pengiriman.fotoBuktiBytes = bytes;
        widget.pengiriman.namaFotoBukti = berkas.name;
        _sedangAmbilFoto = false;
      });
      await PengirimanRepository.instance.simpan(widget.pengiriman);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Foto bukti tersimpan: ${berkas.name}')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _sedangAmbilFoto = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil foto: $e')),
      );
    }
  }

  void _hapusFotoBukti() {
    setState(() {
      widget.pengiriman.fotoBuktiBytes = null;
      widget.pengiriman.namaFotoBukti = null;
    });
    PengirimanRepository.instance.simpan(widget.pengiriman);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pengiriman;
    final sudahDiterima = p.status == 'Diterima';
    final punyaKoordinat =
        p.latitudeDiterima != null && p.longitudeDiterima != null;

    return Scaffold(
      appBar: AppBar(
        title: Text('Detail: ${p.resi}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete, color: Colors.red),
            onPressed: () => _tampilkanDialogKonfirmasi(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Resi: ${p.resi}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Kota Tujuan: ${p.kotaTujuan}'),
                    Text('Status: ${p.status}'),
                    Text('Nama Barang: ${p.barang.nama}'),
                    Text('Harga Satuan: Rp ${p.barang.hargaSatuan}'),
                    Text('Jumlah: ${p.jumlah}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Bagian Tugas 2: Status Diterima & Pencatatan Koordinat
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Serah Terima & Koordinat Lokasi',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    if (!sudahDiterima)
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _sedangCatatLokasi ? null : _tandaiDiterima,
                          icon: _sedangCatatLokasi
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check_circle_outline),
                          label: Text(
                            _sedangCatatLokasi
                                ? 'Membaca Koordinat...'
                                : 'Tandai Diterima & Catat Koordinat',
                          ),
                        ),
                      )
                    else if (punyaKoordinat) ...[
                      Text(
                        'Koordinat diterima: '
                        '${p.latitudeDiterima!.toStringAsFixed(6)}, '
                        '${p.longitudeDiterima!.toStringAsFixed(6)}',
                      ),
                      Text(
                        'Ketelitian: ${p.ketelitianDiterima?.toStringAsFixed(0)} meter',
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PetaArmadaPage(
                                daftarPengiriman: [p],
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('Lihat Titik di Peta'),
                      ),
                    ] else
                      const Text(
                        'Status sudah Diterima (belum ada koordinat tercatat).',
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Bagian Tugas 3: Pengambilan Foto Bukti Serah Terima (image_picker)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Foto Bukti Serah Terima',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    if (p.fotoBuktiBytes != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          p.fotoBuktiBytes!,
                          width: double.infinity,
                          height: 220,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.namaFotoBukti ?? 'bukti_serah_terima.jpg',
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _hapusFotoBukti,
                            icon: const Icon(Icons.close, size: 18),
                            label: const Text('Hapus Foto'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ] else
                      const Text('Belum ada foto bukti serah terima.'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: _sedangAmbilFoto
                                ? null
                                : () => _ambilFoto(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: const Text('Kamera'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _sedangAmbilFoto
                                ? null
                                : () => _ambilFoto(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('Galeri'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                onPressed: () => _tampilkanDialogKonfirmasi(context),
                icon: const Icon(Icons.delete),
                label: const Text('Hapus Data Pengiriman'),
              ),
            ),
          ],
        ),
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

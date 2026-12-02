import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../data/layanan_lokasi.dart';
import '../model/pengiriman.dart';

class PetaArmadaPage extends StatefulWidget {
  final List<Pengiriman> daftarPengiriman;

  const PetaArmadaPage({
    super.key,
    this.daftarPengiriman = const [],
  });

  @override
  State<PetaArmadaPage> createState() => _PetaArmadaPageState();
}

class _PetaArmadaPageState extends State<PetaArmadaPage> {
  final _layanan = LayananLokasi();
  final _peta = MapController();

  // Titik acuan: Gudang Utama Bandung
  static const _gudang = LatLng(-6.8842, 107.5731);

  LatLng? _posisiSaya;
  String? _pesanError;
  double? _ketelitian;
  bool _sedangMemuat = false;

  List<Pengiriman> get _titikDiterima => widget.daftarPengiriman
      .where(
        (p) =>
            p.status == 'Diterima' &&
            p.latitudeDiterima != null &&
            p.longitudeDiterima != null,
      )
      .toList();

  Future<void> _bacaPosisi() async {
    setState(() {
      _pesanError = null;
      _sedangMemuat = true;
    });
    try {
      final Position p = await _layanan.posisiSekarang();
      final titik = LatLng(p.latitude, p.longitude);
      if (!mounted) return;
      setState(() {
        _posisiSaya = titik;
        _ketelitian = p.accuracy;
        _sedangMemuat = false;
      });
      _peta.move(titik, 14);
    } on LokasiDitolak catch (e) {
      if (!mounted) return;
      setState(() {
        _pesanError = e.pesan;
        _sedangMemuat = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pesanError = 'Gagal membaca lokasi: $e';
        _sedangMemuat = false;
      });
    }
  }

  void _tampilkanInfoPenerimaan(Pengiriman p) {
    final lat = p.latitudeDiterima!;
    final lon = p.longitudeDiterima!;
    final ketelitian = p.ketelitianDiterima?.toStringAsFixed(0) ?? '-';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${p.resi} (${p.kotaTujuan}) • ${lat.toStringAsFixed(5)}, '
          '${lon.toStringAsFixed(5)} (±$ketelitian m)',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final jarak = _posisiSaya == null
        ? null
        : _layanan.jarakMeter(
            _gudang.latitude,
            _gudang.longitude,
            _posisiSaya!.latitude,
            _posisiSaya!.longitude,
          );
    final titikDiterima = _titikDiterima;

    return Scaffold(
      appBar: AppBar(title: const Text('Posisi Armada')),
      body: Column(
        children: [
          if (_pesanError != null)
            Container(
              width: double.infinity,
              color: Colors.red.shade50,
              padding: const EdgeInsets.all(12),
              child: Text(
                _pesanError!,
                style: TextStyle(color: Colors.red.shade900),
              ),
            ),
          if (titikDiterima.isNotEmpty)
            Container(
              width: double.infinity,
              color: Colors.green.shade50,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                'Titik serah terima tercatat: ${titikDiterima.length} pengiriman (ketuk penanda hijau untuk detail)',
                style: TextStyle(
                  color: Colors.green.shade900,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          Expanded(
            child: FlutterMap(
              mapController: _peta,
              options: MapOptions(
                initialCenter: titikDiterima.isNotEmpty
                    ? LatLng(
                        titikDiterima.first.latitudeDiterima!,
                        titikDiterima.first.longitudeDiterima!,
                      )
                    : _gudang,
                initialZoom: 12,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'id.ac.ulbi.silog',
                ),
                if (_posisiSaya != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [_gudang, _posisiSaya!],
                        strokeWidth: 3,
                        color: Colors.indigo,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    const Marker(
                      point: _gudang,
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.warehouse,
                        size: 36,
                        color: Colors.brown,
                      ),
                    ),
                    if (_posisiSaya != null)
                      Marker(
                        point: _posisiSaya!,
                        width: 44,
                        height: 44,
                        child: const Icon(
                          Icons.local_shipping,
                          size: 36,
                          color: Colors.indigo,
                        ),
                      ),
                    // Modul 10 Tugas 2: Penanda titik koordinat status Diterima
                    for (final p in titikDiterima)
                      Marker(
                        point: LatLng(
                          p.latitudeDiterima!,
                          p.longitudeDiterima!,
                        ),
                        width: 48,
                        height: 48,
                        child: GestureDetector(
                          onTap: () => _tampilkanInfoPenerimaan(p),
                          child: const Icon(
                            Icons.where_to_vote,
                            size: 38,
                            color: Colors.green,
                          ),
                        ),
                      ),
                  ],
                ),
                const RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution('OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                if (_posisiSaya != null) ...[
                  Text(
                    'Koordinat: ${_posisiSaya!.latitude.toStringAsFixed(6)}, '
                    '${_posisiSaya!.longitude.toStringAsFixed(6)}',
                  ),
                  Text(
                    'Ketelitian: ${_ketelitian?.toStringAsFixed(0)} meter',
                  ),
                  Text(
                    'Jarak dari gudang: '
                    '${(jarak! / 1000).toStringAsFixed(2)} km',
                  ),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _sedangMemuat ? null : _bacaPosisi,
                    icon: _sedangMemuat
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location),
                    label: Text(
                      _sedangMemuat ? 'Membaca Lokasi...' : 'Baca Posisi Saya',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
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


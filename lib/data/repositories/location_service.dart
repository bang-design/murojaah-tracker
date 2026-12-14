import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'settings_repository.dart';

class LocationUpdateResult {
  final bool success;
  final String message;
  final String? resolvedAddress;

  const LocationUpdateResult({
    required this.success,
    required this.message,
    this.resolvedAddress,
  });
}

class LocationService {
  LocationService._();
  static final LocationService instance = LocationService._();

  Future<LocationUpdateResult> updateCurrentLocationOnline() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationUpdateResult(
          success: false,
          message: 'GPS / Layanan Lokasi perangkat mati. Aktifkan lokasi terlebih dahulu.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const LocationUpdateResult(
          success: false,
          message: 'Izin lokasi ditolak. Ketuk ikon lokasi lagi untuk mengizinkan.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
        return const LocationUpdateResult(
          success: false,
          message: 'Izin lokasi diblokir permanen. Silakan aktifkan di Pengaturan Aplikasi.',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );

      String formattedAddress =
          '${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}';

      // Reverse geocoding online ke alamat Indonesia (Kelurahan/Kecamatan, Kota, Provinsi)
      try {
        final uri = Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=jsonv2'
          '&lat=${pos.latitude}&lon=${pos.longitude}&accept-language=id',
        );
        final res = await http.get(
          uri,
          headers: {'User-Agent': 'MurojaahTrackerApp/2.0'},
        ).timeout(const Duration(seconds: 10));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final addr = data['address'] as Map<String, dynamic>?;
          if (addr != null) {
            final suburb = (addr['suburb'] ??
                    addr['village'] ??
                    addr['neighbourhood'] ??
                    addr['city_district'] ??
                    '')
                .toString()
                .trim();
            final city = (addr['city'] ??
                    addr['town'] ??
                    addr['county'] ??
                    addr['regency'] ??
                    '')
                .toString()
                .trim();
            final state = (addr['state'] ?? '').toString().trim();

            final parts = <String>[
              if (suburb.isNotEmpty) suburb,
              if (city.isNotEmpty && city != suburb) city,
              if (state.isNotEmpty && state != city) state,
            ];
            if (parts.isNotEmpty) {
              formattedAddress = parts.join(', ');
            }
          }
        }
      } catch (_) {
        // Jika reverse-geocode timeout tapi GPS dapat, tetap pakai koordinat akurat
      }

      final current = SettingsRepository.instance.current;
      await SettingsRepository.instance.updateSettings(
        current.copyWith(
          currentAddress: formattedAddress,
          latitude: pos.latitude,
          longitude: pos.longitude,
        ),
      );

      return LocationUpdateResult(
        success: true,
        message: 'Lokasi & jadwal sholat diperbarui: $formattedAddress',
        resolvedAddress: formattedAddress,
      );
    } catch (e) {
      return const LocationUpdateResult(
        success: false,
        message: 'Gagal memperbarui lokasi online. Pastikan GPS & internet aktif.',
      );
    }
  }
}

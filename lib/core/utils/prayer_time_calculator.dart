import 'dart:math' as math;

class IndonesiaCity {
  final String id;
  final String name;
  final String province;
  final double latitude;
  final double longitude;
  final double timezoneOffset;

  const IndonesiaCity({
    required this.id,
    required this.name,
    required this.province,
    required this.latitude,
    required this.longitude,
    required this.timezoneOffset,
  });

  String get tzLabel {
    if (timezoneOffset == 7) return 'WIB';
    if (timezoneOffset == 8) return 'WITA';
    return 'WIT';
  }
}

class PrayerSchedule {
  final IndonesiaCity city;
  final DateTime date;
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;

  const PrayerSchedule({
    required this.city,
    required this.date,
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  List<MapEntry<String, DateTime>> get fivePrayers => [
        MapEntry('Subuh', fajr),
        MapEntry('Dzuhur', dhuhr),
        MapEntry('Ashar', asr),
        MapEntry('Maghrib', maghrib),
        MapEntry('Isya', isha),
      ];

  MapEntry<String, DateTime> nextPrayer(DateTime now) {
    for (final entry in fivePrayers) {
      if (entry.value.isAfter(now)) {
        return entry;
      }
    }
    final tomorrow = PrayerTimeCalculator.calculate(
      city: city,
      date: now.add(const Duration(days: 1)),
    );
    return MapEntry('Subuh', tomorrow.fajr);
  }
}

class HijriDate {
  final int day;
  final int month;
  final int year;

  const HijriDate(this.day, this.month, this.year);

  static const List<String> monthNames = [
    'Muharram',
    'Safar',
    'Rabiul Awal',
    'Rabiul Akhir',
    'Jumadil Awal',
    'Jumadil Akhir',
    'Rajab',
    'Syaban',
    'Ramadhan',
    'Syawal',
    'Dzulqadah',
    'Dzulhijjah',
  ];

  String get formatted => '$day ${monthNames[(month - 1).clamp(0, 11)]} $year H';
}

class PrayerTimeCalculator {
  static const List<IndonesiaCity> cities = [
    IndonesiaCity(id: 'banjarbaru', name: 'Banjarbaru', province: 'Kalimantan Selatan', latitude: -3.4422, longitude: 114.8325, timezoneOffset: 8),
    IndonesiaCity(id: 'banjarmasin', name: 'Banjarmasin', province: 'Kalimantan Selatan', latitude: -3.3194, longitude: 114.5908, timezoneOffset: 8),
    IndonesiaCity(id: 'jakarta', name: 'Jakarta', province: 'DKI Jakarta', latitude: -6.2088, longitude: 106.8456, timezoneOffset: 7),
    IndonesiaCity(id: 'bandung', name: 'Bandung', province: 'Jawa Barat', latitude: -6.9175, longitude: 107.6191, timezoneOffset: 7),
    IndonesiaCity(id: 'surabaya', name: 'Surabaya', province: 'Jawa Timur', latitude: -7.2575, longitude: 112.7521, timezoneOffset: 7),
    IndonesiaCity(id: 'yogyakarta', name: 'Yogyakarta', province: 'DI Yogyakarta', latitude: -7.7956, longitude: 110.3695, timezoneOffset: 7),
    IndonesiaCity(id: 'semarang', name: 'Semarang', province: 'Jawa Tengah', latitude: -6.9667, longitude: 110.4167, timezoneOffset: 7),
    IndonesiaCity(id: 'medan', name: 'Medan', province: 'Sumatera Utara', latitude: 3.5952, longitude: 98.6722, timezoneOffset: 7),
    IndonesiaCity(id: 'padang', name: 'Padang', province: 'Sumatera Barat', latitude: -0.9471, longitude: 100.4172, timezoneOffset: 7),
    IndonesiaCity(id: 'palembang', name: 'Palembang', province: 'Sumatera Selatan', latitude: -2.9761, longitude: 104.7754, timezoneOffset: 7),
    IndonesiaCity(id: 'pekanbaru', name: 'Pekanbaru', province: 'Riau', latitude: 0.5071, longitude: 101.4478, timezoneOffset: 7),
    IndonesiaCity(id: 'banda_aceh', name: 'Banda Aceh', province: 'Aceh', latitude: 5.5483, longitude: 95.3238, timezoneOffset: 7),
    IndonesiaCity(id: 'pontianak', name: 'Pontianak', province: 'Kalimantan Barat', latitude: -0.0263, longitude: 109.3425, timezoneOffset: 7),
    IndonesiaCity(id: 'palangkaraya', name: 'Palangkaraya', province: 'Kalimantan Tengah', latitude: -2.2136, longitude: 113.9108, timezoneOffset: 7),
    IndonesiaCity(id: 'balikpapan', name: 'Balikpapan', province: 'Kalimantan Timur', latitude: -1.2379, longitude: 116.8529, timezoneOffset: 8),
    IndonesiaCity(id: 'samarinda', name: 'Samarinda', province: 'Kalimantan Timur', latitude: -0.5022, longitude: 117.1536, timezoneOffset: 8),
    IndonesiaCity(id: 'makassar', name: 'Makassar', province: 'Sulawesi Selatan', latitude: -5.1477, longitude: 119.4327, timezoneOffset: 8),
    IndonesiaCity(id: 'denpasar', name: 'Denpasar', province: 'Bali', latitude: -8.6705, longitude: 115.2126, timezoneOffset: 8),
    IndonesiaCity(id: 'mataram', name: 'Mataram', province: 'NTB', latitude: -8.5833, longitude: 116.1167, timezoneOffset: 8),
    IndonesiaCity(id: 'manado', name: 'Manado', province: 'Sulawesi Utara', latitude: 1.4748, longitude: 124.8421, timezoneOffset: 8),
  ];

  static IndonesiaCity cityById(String id) {
    return cities.firstWhere(
      (c) => c.id == id,
      orElse: () => cities.first,
    );
  }

  static double inferIndonesiaTimezone(double longitude) {
    if (longitude < 114.2) return 7.0; // WIB
    if (longitude < 126.0) return 8.0; // WITA
    return 9.0; // WIT
  }

  static PrayerSchedule calculateFromCoordinates({
    required double latitude,
    required double longitude,
    required String addressLabel,
    required DateTime date,
  }) {
    final tz = inferIndonesiaTimezone(longitude);
    final customLocation = IndonesiaCity(
      id: 'gps_current',
      name: addressLabel,
      province: 'GPS Online',
      latitude: latitude,
      longitude: longitude,
      timezoneOffset: tz,
    );
    return calculate(city: customLocation, date: date);
  }

  static PrayerSchedule calculate({
    required IndonesiaCity city,
    required DateTime date,
  }) {
    final jd = _julianDay(date.year, date.month, date.day) - city.longitude / (15.0 * 24.0);
    final sunPos = _sunPosition(jd + 0.5);
    final decl = sunPos[0];
    final eqT = sunPos[1];

    final dhuhrHour = _fixHour(12.0 + city.timezoneOffset - city.longitude / 15.0 - eqT);
    final sunriseHour = dhuhrHour - _sunAngleTime(0.833, city.latitude, decl);
    final sunsetHour = dhuhrHour + _sunAngleTime(0.833, city.latitude, decl);
    final fajrHour = dhuhrHour - _sunAngleTime(20.0, city.latitude, decl);
    final ishaHour = dhuhrHour + _sunAngleTime(18.0, city.latitude, decl);

    final asrAngle = -_arccot(1.0 + _tan((city.latitude - decl).abs()));
    final asrHour = dhuhrHour + _sunAngleTime(asrAngle, city.latitude, decl);

    return PrayerSchedule(
      city: city,
      date: DateTime(date.year, date.month, date.day),
      fajr: _toDateTime(date, fajrHour, ihtiyatMinutes: 2),
      sunrise: _toDateTime(date, sunriseHour, ihtiyatMinutes: 0),
      dhuhr: _toDateTime(date, dhuhrHour, ihtiyatMinutes: 2),
      asr: _toDateTime(date, asrHour, ihtiyatMinutes: 2),
      maghrib: _toDateTime(date, sunsetHour, ihtiyatMinutes: 2),
      isha: _toDateTime(date, ishaHour, ihtiyatMinutes: 2),
    );
  }

  static HijriDate toHijri(DateTime g) {
    final jd = _gregorianToJulianInt(g.year, g.month, g.day);
    int l = jd - 1948440 + 10632;
    final n = ((l - 1) / 10631).floor();
    l = l - 10631 * n + 354;
    final j = (((10985 - l) / 5316).floor()) * (((50 * l) / 17719).floor()) +
        ((l / 5670).floor()) * (((43 * l) / 15238).floor());
    l = l -
        (((30 - j) / 15).floor()) * (((17719 * j) / 50).floor()) -
        ((j / 16).floor()) * (((15238 * j) / 43).floor()) +
        29;
    final month = ((24 * l) / 709).floor();
    final day = l - ((709 * month) / 24).floor();
    final year = 30 * n + j - 30;
    return HijriDate(day, month, year);
  }

  static int _gregorianToJulianInt(int y, int m, int d) {
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        d +
        b -
        1524;
  }

  static double _julianDay(int year, int month, int day) {
    if (month <= 2) {
      year -= 1;
      month += 12;
    }
    final a = (year / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (year + 4716)).floor() +
        (30.6001 * (month + 1)).floor() +
        day +
        b -
        1524.5;
  }

  static List<double> _sunPosition(double jd) {
    final d = jd - 2451545.0;
    final g = _fixAngle(357.529 + 0.98560028 * d);
    final q = _fixAngle(280.459 + 0.98564736 * d);
    final l = _fixAngle(q + 1.915 * _sin(g) + 0.020 * _sin(2 * g));
    final e = 23.439 - 0.00000036 * d;
    final ra = _arctan2(_cos(e) * _sin(l), _cos(l)) / 15.0;
    final decl = _arcsin(_sin(e) * _sin(l));
    final eqT = q / 15.0 - _fixHour(ra);
    return [decl, eqT];
  }

  static double _sunAngleTime(double angle, double lat, double decl) {
    final num = -_sin(angle) - _sin(lat) * _sin(decl);
    final den = _cos(lat) * _cos(decl);
    final ratio = (num / den).clamp(-1.0, 1.0);
    return _arccos(ratio) / 15.0;
  }

  static DateTime _toDateTime(DateTime base, double hours, {int ihtiyatMinutes = 0}) {
    final totalMinutes = (hours * 60).round() + ihtiyatMinutes;
    final h = (totalMinutes ~/ 60) % 24;
    final m = totalMinutes % 60;
    return DateTime(base.year, base.month, base.day, h, m);
  }

  static double _dtr(double d) => d * math.pi / 180.0;
  static double _rtd(double r) => r * 180.0 / math.pi;
  static double _sin(double d) => math.sin(_dtr(d));
  static double _cos(double d) => math.cos(_dtr(d));
  static double _tan(double d) => math.tan(_dtr(d));
  static double _arcsin(double x) => _rtd(math.asin(x));
  static double _arccos(double x) => _rtd(math.acos(x));
  static double _arctan2(double y, double x) => _rtd(math.atan2(y, x));
  static double _arccot(double x) => _rtd(math.atan(1.0 / x));

  static double _fixAngle(double a) {
    a = a - 360.0 * (a / 360.0).floor();
    return a < 0 ? a + 360.0 : a;
  }

  static double _fixHour(double h) {
    h = h - 24.0 * (h / 24.0).floor();
    return h < 0 ? h + 24.0 : h;
  }
}

import 'dart:convert';

import 'package:http/http.dart' as http;

class WeatherLocation {
  const WeatherLocation({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.region = '',
    this.country = '',
  });

  final String id;
  final String name;
  final String region;
  final String country;
  final double latitude;
  final double longitude;

  String get label => [name, if (region.isNotEmpty) region].join(', ');
  String get subtitle => [region, country].where((part) => part.isNotEmpty).join(' · ');

  Map<String, Object> toJson() => {
        'id': id,
        'name': name,
        'region': region,
        'country': country,
        'latitude': latitude,
        'longitude': longitude,
      };

  factory WeatherLocation.fromJson(Map<String, dynamic> json) => WeatherLocation(
        id: json['id'] as String,
        name: json['name'] as String,
        region: json['region'] as String? ?? '',
        country: json['country'] as String? ?? '',
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
      );

  factory WeatherLocation.fromGeocoding(Map<String, dynamic> json) {
    final latitude = (json['latitude'] as num).toDouble();
    final longitude = (json['longitude'] as num).toDouble();
    final region = json['admin1'] as String? ?? '';
    final country = json['country'] as String? ?? '';
    final name = json['name'] as String? ?? 'Unknown location';
    return WeatherLocation(
      id: '${latitude.toStringAsFixed(3)},${longitude.toStringAsFixed(3)}',
      name: name,
      region: region,
      country: country,
      latitude: latitude,
      longitude: longitude,
    );
  }
}

class DailyWeather {
  const DailyWeather({
    required this.date,
    required this.minimum,
    required this.maximum,
    required this.weatherCode,
    required this.precipitation,
    required this.windMaximum,
  });

  final DateTime date;
  final double minimum;
  final double maximum;
  final int weatherCode;
  final double precipitation;
  final double windMaximum;
}

class PressureLevel {
  const PressureLevel({
    required this.pressure,
    required this.heightAboveGround,
    required this.temperature,
    required this.windSpeed,
    required this.windDirection,
    required this.humidity,
  });

  final int pressure;
  final double heightAboveGround;
  final double temperature;
  final double windSpeed;
  final double windDirection;
  final double humidity;
}

class WeatherReport {
  const WeatherReport({
    required this.location,
    required this.timezone,
    required this.elevation,
    required this.observedAt,
    required this.temperature,
    required this.feelsLike,
    required this.minimum,
    required this.maximum,
    required this.weatherCode,
    required this.humidity,
    required this.dewPoint,
    required this.precipitation,
    required this.rain,
    required this.showers,
    required this.snowfall,
    required this.snowDepth,
    required this.pressure,
    required this.surfacePressure,
    required this.cloudCover,
    required this.lowCloudCover,
    required this.midCloudCover,
    required this.highCloudCover,
    required this.visibility,
    required this.uvIndex,
    required this.windSpeed,
    required this.windDirection,
    required this.windGust,
    required this.freezingLevel,
    required this.radiation,
    required this.vapourPressureDeficit,
    required this.sunrise,
    required this.sunset,
    required this.daily,
    required this.pressureProfile,
    required this.hourly,
  });

  final WeatherLocation location;
  final String timezone;
  final double elevation;
  final DateTime observedAt;
  final double temperature;
  final double feelsLike;
  final double minimum;
  final double maximum;
  final int weatherCode;
  final double humidity;
  final double dewPoint;
  final double precipitation;
  final double rain;
  final double showers;
  final double snowfall;
  final double snowDepth;
  final double pressure;
  final double surfacePressure;
  final double cloudCover;
  final double lowCloudCover;
  final double midCloudCover;
  final double highCloudCover;
  final double visibility;
  final double uvIndex;
  final double windSpeed;
  final double windDirection;
  final double windGust;
  final double freezingLevel;
  final double radiation;
  final double vapourPressureDeficit;
  final String sunrise;
  final String sunset;
  final List<DailyWeather> daily;
  final List<PressureLevel> pressureProfile;
  final Map<String, dynamic> hourly;

  String get condition => weatherDescription(weatherCode);
  String get windCardinal => compassDirection(windDirection);

  static double number(Object? value, [double fallback = 0]) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? fallback;
    return fallback;
  }

  static double _hourValue(Map<String, dynamic> hour, String key) =>
      number(hour[key]);

  factory WeatherReport.fromJson(
    WeatherLocation location,
    Map<String, dynamic> json,
  ) {
    final current = json['current'] as Map<String, dynamic>? ?? {};
    final hourly = json['hourly'] as Map<String, dynamic>? ?? {};
    final times = (hourly['time'] as List<dynamic>? ?? []).cast<String>();
    final currentTime = DateTime.tryParse(current['time'] as String? ?? '') ?? DateTime.now();
    var closestIndex = 0;
    var closestDifference = const Duration(days: 365);
    for (var index = 0; index < times.length; index++) {
      final parsed = DateTime.tryParse(times[index]);
      if (parsed == null) continue;
      final difference = parsed.difference(currentTime).abs();
      if (difference < closestDifference) {
        closestDifference = difference;
        closestIndex = index;
      }
    }

    final currentHour = <String, dynamic>{};
    for (final entry in hourly.entries) {
      final values = entry.value;
      if (values is List && closestIndex < values.length) {
        currentHour[entry.key] = values[closestIndex];
      }
    }
    final dailyRaw = json['daily'] as Map<String, dynamic>? ?? {};
    final dailyTimes = (dailyRaw['time'] as List<dynamic>? ?? []).cast<String>();
    final dailyForecast = <DailyWeather>[];
    for (var index = 0; index < dailyTimes.length; index++) {
      double at(String key) {
        final values = dailyRaw[key] as List<dynamic>? ?? [];
        return index < values.length ? number(values[index]) : 0;
      }

      final date = DateTime.tryParse(dailyTimes[index]);
      if (date == null) continue;
      dailyForecast.add(DailyWeather(
        date: date,
        minimum: at('temperature_2m_min'),
        maximum: at('temperature_2m_max'),
        weatherCode: at('weather_code').round(),
        precipitation: at('precipitation_sum'),
        windMaximum: at('wind_speed_10m_max'),
      ));
    }

    final elevation = number(json['elevation']);
    final profile = <PressureLevel>[];
    for (final pressure in [1000, 975, 950, 925, 900, 850, 800, 700, 600, 500]) {
      final height = _hourValue(currentHour, 'geopotential_height_${pressure}hPa');
      final heightAboveGround = height - elevation;
      final temperature = _hourValue(currentHour, 'temperature_${pressure}hPa');
      final windSpeed = _hourValue(currentHour, 'wind_speed_${pressure}hPa');
      if (height <= 0 || temperature == 0 && windSpeed == 0) continue;
      if (heightAboveGround < 0 || heightAboveGround > 1500) continue;
      profile.add(PressureLevel(
        pressure: pressure,
        heightAboveGround: heightAboveGround,
        temperature: temperature,
        windSpeed: windSpeed,
        windDirection: _hourValue(currentHour, 'wind_direction_${pressure}hPa'),
        humidity: _hourValue(currentHour, 'relative_humidity_${pressure}hPa'),
      ));
    }
    profile.sort((a, b) => a.heightAboveGround.compareTo(b.heightAboveGround));

    double currentValue(String key, {String? hourlyKey}) {
      final value = current[key];
      return value == null ? _hourValue(currentHour, hourlyKey ?? key) : number(value);
    }

    String dailyTime(String key) {
      final values = dailyRaw[key] as List<dynamic>? ?? [];
      return values.isEmpty ? '' : values.first as String;
    }

    return WeatherReport(
      location: location,
      timezone: json['timezone'] as String? ?? 'UTC',
      elevation: elevation,
      observedAt: currentTime,
      temperature: currentValue('temperature_2m'),
      feelsLike: currentValue('apparent_temperature'),
      minimum: dailyForecast.isEmpty ? 0 : dailyForecast.first.minimum,
      maximum: dailyForecast.isEmpty ? 0 : dailyForecast.first.maximum,
      weatherCode: currentValue('weather_code').round(),
      humidity: currentValue('relative_humidity_2m'),
      dewPoint: currentValue('dew_point_2m'),
      precipitation: currentValue('precipitation'),
      rain: currentValue('rain'),
      showers: currentValue('showers'),
      snowfall: currentValue('snowfall'),
      snowDepth: _hourValue(currentHour, 'snow_depth'),
      pressure: currentValue('pressure_msl'),
      surfacePressure: currentValue('surface_pressure'),
      cloudCover: currentValue('cloud_cover'),
      lowCloudCover: _hourValue(currentHour, 'cloud_cover_low'),
      midCloudCover: _hourValue(currentHour, 'cloud_cover_mid'),
      highCloudCover: _hourValue(currentHour, 'cloud_cover_high'),
      visibility: _hourValue(currentHour, 'visibility'),
      uvIndex: _hourValue(currentHour, 'uv_index'),
      windSpeed: currentValue('wind_speed_10m'),
      windDirection: currentValue('wind_direction_10m'),
      windGust: currentValue('wind_gusts_10m'),
      freezingLevel: _hourValue(currentHour, 'freezing_level_height'),
      radiation: _hourValue(currentHour, 'shortwave_radiation'),
      vapourPressureDeficit: _hourValue(currentHour, 'vapour_pressure_deficit'),
      sunrise: dailyTime('sunrise'),
      sunset: dailyTime('sunset'),
      daily: dailyForecast,
      pressureProfile: profile,
      hourly: hourly,
    );
  }
}

class WeatherService {
  WeatherService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static final _hourlyVariables = [
    'temperature_2m', 'relative_humidity_2m', 'dew_point_2m',
    'apparent_temperature', 'precipitation_probability', 'precipitation',
    'rain', 'showers', 'snowfall', 'snow_depth', 'weather_code',
    'pressure_msl', 'surface_pressure', 'cloud_cover', 'cloud_cover_low',
    'cloud_cover_mid', 'cloud_cover_high', 'visibility', 'evapotranspiration',
    'et0_fao_evapotranspiration', 'vapour_pressure_deficit', 'wind_speed_10m',
    'wind_direction_10m', 'wind_gusts_10m', 'shortwave_radiation', 'uv_index',
    'freezing_level_height', 'temperature_80m', 'temperature_120m',
    'temperature_180m', 'wind_speed_80m', 'wind_speed_120m', 'wind_speed_180m',
    for (final pressure in [1000, 975, 950, 925, 900, 850, 800, 700, 600, 500])
      'temperature_${pressure}hPa',
    for (final pressure in [1000, 975, 950, 925, 900, 850, 800, 700, 600, 500])
      'relative_humidity_${pressure}hPa',
    for (final pressure in [1000, 975, 950, 925, 900, 850, 800, 700, 600, 500])
      'wind_speed_${pressure}hPa',
    for (final pressure in [1000, 975, 950, 925, 900, 850, 800, 700, 600, 500])
      'wind_direction_${pressure}hPa',
    for (final pressure in [1000, 975, 950, 925, 900, 850, 800, 700, 600, 500])
      'geopotential_height_${pressure}hPa',
  ];

  Future<List<WeatherLocation>> search(String query) async {
    final normalized = query.trim();
    if (normalized.length < 2) return const [];
    final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': normalized,
      'count': '8',
      'language': 'en',
      'format': 'json',
    });
    final json = await _get(uri);
    final results = json['results'] as List<dynamic>? ?? [];
    return results
        .whereType<Map<String, dynamic>>()
        .map(WeatherLocation.fromGeocoding)
        .toList();
  }

  Future<WeatherLocation> reverseGeocode(double latitude, double longitude) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'lat': latitude.toString(),
      'lon': longitude.toString(),
      'format': 'jsonv2',
      'zoom': '10',
    });
    final json = await _get(uri, headers: const {'User-Agent': 'ParcelWeather/1.0'});
    final address = json['address'] as Map<String, dynamic>? ?? {};
    final name = address['city'] as String? ??
        address['town'] as String? ??
        address['village'] as String? ??
        address['municipality'] as String? ??
        address['county'] as String? ??
        'Current location';
    final country = address['country'] as String? ?? '';
    final code = address['country_code'] as String? ?? '';
    return WeatherLocation(
      id: '${latitude.toStringAsFixed(3)},${longitude.toStringAsFixed(3)}',
      name: name,
      region: '',
      country: country.isNotEmpty ? country : code.toUpperCase(),
      latitude: latitude,
      longitude: longitude,
    );
  }

  Future<WeatherReport> forecast(WeatherLocation location) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': location.latitude.toString(),
      'longitude': location.longitude.toString(),
      'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,rain,showers,snowfall,weather_code,cloud_cover,pressure_msl,surface_pressure,wind_speed_10m,wind_direction_10m,wind_gusts_10m',
      'hourly': _hourlyVariables.join(','),
      'daily': 'temperature_2m_max,temperature_2m_min,weather_code,precipitation_sum,wind_speed_10m_max,sunrise,sunset,uv_index_max',
      'forecast_days': '7',
      'timezone': 'auto',
      'wind_speed_unit': 'kmh',
      'temperature_unit': 'celsius',
    });
    return WeatherReport.fromJson(location, await _get(uri));
  }

  Future<Map<String, dynamic>> _get(
    Uri uri, {
    Map<String, String> headers = const {},
  }) async {
    final response = await _client
        .get(uri, headers: headers)
        .timeout(const Duration(seconds: 18));
    final body = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final reason = body is Map<String, dynamic>
          ? body['reason'] as String? ?? 'Request failed (${response.statusCode})'
          : 'Request failed (${response.statusCode})';
      throw WeatherException(reason);
    }
    if (body is! Map<String, dynamic>) {
      throw const WeatherException('The weather service returned an unexpected response.');
    }
    if (body['error'] == true) {
      throw WeatherException(body['reason'] as String? ?? 'Weather data is unavailable.');
    }
    return body;
  }
}

class WeatherException implements Exception {
  const WeatherException(this.message);
  final String message;
  @override
  String toString() => message;
}

String compassDirection(double degrees) {
  const points = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  final index = ((degrees % 360 + 360) % 360 / 45).round() % points.length;
  return points[index];
}

String weatherDescription(int code) => switch (code) {
      0 => 'Clear sky',
      1 => 'Mainly clear',
      2 => 'Partly cloudy',
      3 => 'Overcast',
      45 || 48 => 'Fog',
      51 || 53 || 55 || 56 || 57 => 'Drizzle',
      61 || 63 || 65 || 66 || 67 => 'Rain',
      71 || 73 || 75 || 77 => 'Snow',
      80 || 81 || 82 => 'Rain showers',
      85 || 86 => 'Snow showers',
      95 || 96 || 97 || 99 => 'Thunderstorm',
      _ => 'Conditions unavailable',
    };

String weatherGlyph(int code, {bool isDay = true}) => switch (code) {
      0 => isDay ? '☀' : '☾',
      1 || 2 => '◒',
      3 => '☁',
      45 || 48 => '≋',
      51 || 53 || 55 || 56 || 57 || 61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => '☂',
      71 || 73 || 75 || 77 || 85 || 86 => '❄',
      95 || 96 || 97 || 99 => 'ϟ',
      _ => '◌',
    };
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel_weather/weather_service.dart';

void main() {
  group('compassDirection', () {
    test('converts degrees to the nearest compass point', () {
      expect(compassDirection(0), 'N');
      expect(compassDirection(45), 'NE');
      expect(compassDirection(180), 'S');
      expect(compassDirection(270), 'W');
      expect(compassDirection(-90), 'W');
      expect(compassDirection(359), 'N');
    });
  });

  test('maps WMO weather codes to readable conditions', () {
    expect(weatherDescription(0), 'Clear sky');
    expect(weatherDescription(63), 'Rain');
    expect(weatherDescription(95), 'Thunderstorm');
    expect(weatherDescription(999), 'Conditions unavailable');
  });

  test('parses current, daily and above-ground pressure-level data', () {
    const location = WeatherLocation(
      id: '51.500,-0.120',
      name: 'London',
      country: 'United Kingdom',
      latitude: 51.5,
      longitude: -0.12,
    );
    final report = WeatherReport.fromJson(location, {
      'elevation': 50,
      'timezone': 'Europe/London',
      'current': {
        'time': '2026-12-08T12:00',
        'temperature_2m': 15.4,
        'relative_humidity_2m': 70,
        'apparent_temperature': 14.8,
        'precipitation': 0.2,
        'rain': 0.2,
        'showers': 0,
        'snowfall': 0,
        'weather_code': 3,
        'cloud_cover': 80,
        'pressure_msl': 1012,
        'surface_pressure': 1006,
        'wind_speed_10m': 12,
        'wind_direction_10m': 270,
        'wind_gusts_10m': 18,
      },
      'hourly': {
        'time': ['2026-12-08T12:00'],
        'dew_point_2m': [9.6],
        'visibility': [12000],
        'uv_index': [1.2],
        'snow_depth': [0],
        'freezing_level_height': [2100],
        'shortwave_radiation': [70],
        'vapour_pressure_deficit': [0.3],
        'precipitation_probability': [35],
        'temperature_1000hPa': [11],
        'relative_humidity_1000hPa': [82],
        'wind_speed_1000hPa': [8],
        'wind_direction_1000hPa': [270],
        'geopotential_height_1000hPa': [150],
      },
      'daily': {
        'time': ['2026-12-08'],
        'temperature_2m_min': [9],
        'temperature_2m_max': [19],
        'weather_code': [3],
        'precipitation_sum': [1.2],
        'wind_speed_10m_max': [22],
        'sunrise': ['2026-12-08T07:52'],
        'sunset': ['2026-12-08T15:52'],
      },
    });

    expect(report.temperature, 15.4);
    expect(report.minimum, 9);
    expect(report.maximum, 19);
    expect(report.windCardinal, 'W');
    expect(report.pressureProfile, hasLength(1));
    expect(report.pressureProfile.single.heightAboveGround, 100);
    expect(report.pressureProfile.single.windDirection, 270);
    expect(report.daily.single.precipitation, 1.2);
  });
}
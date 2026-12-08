import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../weather_service.dart';
import '../widgets/app_widgets.dart';

class WeatherDetailScreen extends StatelessWidget {
  const WeatherDetailScreen({super.key, required this.controller, required this.location});

  final AppController controller;
  final WeatherLocation location;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final report = controller.reports[location.id];
        return Scaffold(
          appBar: AppBar(
            title: Text(location.name),
            actions: [
              IconButton(
                tooltip: 'Refresh forecast',
                onPressed: () => controller.refresh(location),
                icon: controller.refreshing[location.id] == true
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: report == null
              ? _LoadingDetail(error: controller.weatherErrors[location.id], onRetry: () => controller.refresh(location))
              : SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 34),
                        children: [
                          _CurrentConditions(report: report),
                          const SizedBox(height: 26),
                          _SectionTitle(title: '7-day outlook', detail: 'Daily high / low · precipitation · peak wind'),
                          const SizedBox(height: 12),
                          _DailyForecast(report: report),
                          const SizedBox(height: 28),
                          _SectionTitle(title: 'Atmospheric profile', detail: 'Pressure surfaces · height above local ground'),
                          const SizedBox(height: 8),
                          Text(
                            'Open-Meteo pressure levels have changing heights. Rows show the nearest model levels with their actual estimated height; they are not fixed 100 m samples.',
                            style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                          ),
                          const SizedBox(height: 12),
                          _PressureProfile(report: report),
                          const SizedBox(height: 28),
                          _SectionTitle(title: 'Current atmosphere', detail: 'Model values for ${report.observedAt.toLocal().toString().substring(0, 16)}'),
                          const SizedBox(height: 12),
                          _MetricGrid(report: report),
                          const SizedBox(height: 22),
                          Text(
                            'Source: Open-Meteo · ${report.timezone} · ${report.elevation.round()} m elevation',
                            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _LoadingDetail extends StatelessWidget {
  const _LoadingDetail({required this.error, required this.onRetry});
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (error == null) const CircularProgressIndicator() else const Icon(Icons.cloud_off_outlined, size: 40),
            const SizedBox(height: 14),
            Text(error ?? 'Loading forecast…'),
            if (error != null) ...[
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
            ],
          ],
        ),
      );
}

class _CurrentConditions extends StatelessWidget {
  const _CurrentConditions({required this.report});
  final WeatherReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 26,
        runSpacing: 20,
        children: [
          SizedBox(
            width: 280,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionEyebrow(report.location.subtitle.isEmpty ? 'Local weather' : report.location.subtitle, color: theme.colorScheme.primary),
                const SizedBox(height: 8),
                Text('${report.temperature.round()}°', style: theme.textTheme.headlineLarge?.copyWith(fontSize: 62)),
                Text(report.condition, style: theme.textTheme.titleLarge),
                const SizedBox(height: 7),
                Text('Feels like ${report.feelsLike.round()}°', style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          WeatherGlyph(code: report.weatherCode, size: 84),
          Wrap(
            spacing: 22,
            runSpacing: 14,
            children: [
              _QuickValue(label: 'HIGH', value: '${report.maximum.round()}°'),
              _QuickValue(label: 'LOW', value: '${report.minimum.round()}°'),
              _QuickValue(label: 'WIND', value: '${report.windSpeed.round()} ${report.windCardinal}'),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickValue extends StatelessWidget {
  const _QuickValue({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionEyebrow(label),
          const SizedBox(height: 5),
          Text(value, style: Theme.of(context).textTheme.titleLarge),
        ],
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.detail});
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 22)),
          const SizedBox(height: 4),
          Text(detail, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}

class _DailyForecast extends StatelessWidget {
  const _DailyForecast({required this.report});
  final WeatherReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return SizedBox(
      height: 142,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: report.daily.length,
        separatorBuilder: (_, _) => const SizedBox(width: 9),
        itemBuilder: (context, index) {
          final day = report.daily[index];
          return Container(
            width: 112,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(index == 0 ? 'TODAY' : weekdays[day.date.weekday - 1].toUpperCase(), style: TextStyle(fontFamily: 'monospace', fontSize: 9, color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 8),
                WeatherGlyph(code: day.weatherCode, size: 23),
                const Spacer(),
                Text('${day.maximum.round()}° / ${day.minimum.round()}°', style: theme.textTheme.labelLarge),
                Text('${day.precipitation.toStringAsFixed(1)} mm · ${day.windMaximum.round()} km/h', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PressureProfile extends StatelessWidget {
  const _PressureProfile({required this.report});
  final WeatherReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final levels = report.pressureProfile.where((level) => level.heightAboveGround >= 100 && level.heightAboveGround <= 1000).toList();
    if (levels.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(6), border: Border.all(color: theme.dividerColor)),
        child: Text('Pressure-level readings from 100–1,000 m are not available for this forecast.', style: theme.textTheme.bodyMedium),
      );
    }
    return Container(
      decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(6), border: Border.all(color: theme.dividerColor)),
      child: Column(
        children: [
          const _ProfileRow(isHeader: true),
          for (var index = 0; index < levels.length; index++) ...[
            if (index > 0) Divider(height: 1, color: theme.dividerColor),
            _ProfileRow(level: levels[index]),
          ],
        ],
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({this.level, this.isHeader = false});
  final PressureLevel? level;
  final bool isHeader;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = TextStyle(
      fontFamily: isHeader ? 'monospace' : null,
      fontSize: isHeader ? 9 : 13,
      fontWeight: isHeader ? FontWeight.w700 : FontWeight.w500,
      color: isHeader ? theme.colorScheme.onSurfaceVariant : theme.colorScheme.onSurface,
    );
    Widget cell(String value, {bool alignEnd = false}) => Expanded(
          child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: alignEnd ? TextAlign.right : TextAlign.left, style: style),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          cell(isHeader ? 'HEIGHT' : '${level!.heightAboveGround.round()} m'),
          cell(isHeader ? 'PRESSURE' : '${level!.pressure} hPa', alignEnd: true),
          cell(isHeader ? 'TEMP' : '${level!.temperature.round()}°', alignEnd: true),
          cell(isHeader ? 'WIND' : '${level!.windSpeed.round()} km/h ${compassDirection(level!.windDirection)}', alignEnd: true),
        ],
      ),
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.report});
  final WeatherReport report;

  double _currentHour(String name, [double fallback = 0]) {
    final hourly = report.hourly;
    final times = hourly['time'] as List<dynamic>? ?? [];
    final values = hourly[name] as List<dynamic>? ?? [];
    if (times.isEmpty || values.isEmpty) return fallback;
    var closest = -1;
    var difference = const Duration(days: 365);
    for (var index = 0; index < times.length && index < values.length; index++) {
      final time = DateTime.tryParse(times[index] as String);
      if (time == null) continue;
      final currentDifference = time.difference(report.observedAt).abs();
      if (currentDifference < difference) {
        closest = index;
        difference = currentDifference;
      }
    }
    return closest < 0 ? fallback : WeatherReport.number(values[closest], fallback);
  }

  @override
  Widget build(BuildContext context) {
    final metrics = <({IconData icon, String label, String value, String unit})>[
      (icon: Icons.thermostat_rounded, label: 'Feels like', value: report.feelsLike.round().toString(), unit: '°C'),
      (icon: Icons.water_drop_outlined, label: 'Humidity', value: report.humidity.round().toString(), unit: '%'),
      (icon: Icons.water_drop_outlined, label: 'Dew point', value: report.dewPoint.round().toString(), unit: '°C'),
      (icon: Icons.air_rounded, label: 'Wind', value: '${report.windSpeed.round()} ${report.windCardinal}', unit: 'km/h'),
      (icon: Icons.air_rounded, label: 'Wind gusts', value: report.windGust.round().toString(), unit: 'km/h'),
      (icon: Icons.speed_rounded, label: 'Sea-level pressure', value: report.pressure.round().toString(), unit: 'hPa'),
      (icon: Icons.speed_rounded, label: 'Surface pressure', value: report.surfacePressure.round().toString(), unit: 'hPa'),
      (icon: Icons.cloud_outlined, label: 'Cloud cover', value: report.cloudCover.round().toString(), unit: '%'),
      (icon: Icons.cloud_outlined, label: 'Low / mid / high cloud', value: '${report.lowCloudCover.round()} / ${report.midCloudCover.round()} / ${report.highCloudCover.round()}', unit: '%'),
      (icon: Icons.visibility_outlined, label: 'Visibility', value: (report.visibility / 1000).toStringAsFixed(1), unit: 'km'),
      (icon: Icons.umbrella_outlined, label: 'Precipitation chance', value: _currentHour('precipitation_probability').round().toString(), unit: '%'),
      (icon: Icons.water_drop_outlined, label: 'Precipitation / rain', value: '${report.precipitation.toStringAsFixed(1)} / ${report.rain.toStringAsFixed(1)}', unit: 'mm'),
      (icon: Icons.grain_rounded, label: 'Showers / snowfall', value: '${report.showers.toStringAsFixed(1)} / ${report.snowfall.toStringAsFixed(1)}', unit: 'mm / cm'),
      (icon: Icons.ac_unit_rounded, label: 'Snow depth', value: report.snowDepth.toStringAsFixed(2), unit: 'm'),
      (icon: Icons.wb_sunny_outlined, label: 'UV index', value: _currentHour('uv_index').toStringAsFixed(1), unit: 'index'),
      (icon: Icons.wb_sunny_outlined, label: 'Solar radiation', value: _currentHour('shortwave_radiation').round().toString(), unit: 'W/m²'),
      (icon: Icons.grass_outlined, label: 'Evapotranspiration', value: _currentHour('evapotranspiration').toStringAsFixed(2), unit: 'mm'),
      (icon: Icons.grass_outlined, label: 'Reference ET₀', value: _currentHour('et0_fao_evapotranspiration').toStringAsFixed(2), unit: 'mm'),
      (icon: Icons.air_rounded, label: 'Vapour pressure deficit', value: _currentHour('vapour_pressure_deficit').toStringAsFixed(2), unit: 'kPa'),
      (icon: Icons.ac_unit_rounded, label: 'Freezing level', value: report.freezingLevel.round().toString(), unit: 'm'),
      (icon: Icons.wb_twilight_rounded, label: 'Sunrise', value: _clock(report.sunrise), unit: ''),
      (icon: Icons.wb_twilight_rounded, label: 'Sunset', value: _clock(report.sunset), unit: ''),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 540 ? 2 : constraints.maxWidth < 840 ? 3 : 4;
        final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final metric in metrics)
              SizedBox(
                width: width,
                child: _MetricTile(icon: metric.icon, label: metric.label, value: metric.value, unit: metric.unit),
              ),
          ],
        );
      },
    );
  }

  String _clock(String value) {
    if (value.length < 16) return '--:--';
    return value.substring(11, 16);
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.icon, required this.label, required this.value, required this.unit});
  final IconData icon;
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 116),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Text('$value${unit.isEmpty ? '' : ' $unit'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../weather_service.dart';
import '../widgets/app_widgets.dart';
import 'settings_screen.dart';
import 'weather_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      key: _scaffoldKey,
      drawer: _NavigationDrawer(controller: widget.controller),
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Open menu',
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          icon: const Icon(Icons.menu_rounded),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            BrandMark(color: theme.colorScheme.primary, size: 31),
            const SizedBox(width: 10),
            Text('ParcelWeather', style: theme.textTheme.titleLarge?.copyWith(fontSize: 17)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh forecasts',
            onPressed: widget.controller.refreshAll,
            icon: const Icon(Icons.refresh_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _openSearch(context),
              icon: const Icon(Icons.add_rounded, size: 19),
              label: const Text('Add location'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1260),
            child: RefreshIndicator(
              onRefresh: widget.controller.refreshAll,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth < 610 ? 1 : constraints.maxWidth < 940 ? 2 : 3;
                  return CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(child: _DashboardHeading(controller: widget.controller)),
                      if (widget.controller.locations.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: _EmptyLocations(
                            onAdd: () => _openSearch(context),
                            onCurrent: widget.controller.useCurrentLocation,
                            error: widget.controller.locationError,
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                          sliver: SliverGrid(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final location = widget.controller.locations[index];
                                return LocationWeatherCard(
                                  location: location,
                                  report: widget.controller.reports[location.id],
                                  loading: widget.controller.refreshing[location.id] == true,
                                  error: widget.controller.weatherErrors[location.id],
                                  isPrimary: index == 0,
                                  onRefresh: () => widget.controller.refresh(location),
                                  onOpen: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                    builder: (_) => WeatherDetailScreen(controller: widget.controller, location: location),
                                  )),
                                  onMakePrimary: () => widget.controller.moveLocationToFront(location),
                                  onRemove: () => widget.controller.removeLocation(location),
                                );
                              },
                              childCount: widget.controller.locations.length,
                            ),
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: columns,
                              crossAxisSpacing: 14,
                              mainAxisSpacing: 14,
                              childAspectRatio: columns == 1 ? 1.62 : 1.38,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openSearch(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AddLocationDialog(controller: widget.controller),
    );
  }
}

class _DashboardHeading extends StatelessWidget {
  const _DashboardHeading({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = controller.primaryReport;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 30, 22, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionEyebrow('Your locations', color: theme.colorScheme.primary),
                const SizedBox(height: 8),
                Text(
                  report == null ? 'Weather desk' : 'Good day, ${controller.displayName.split(' ').first}.',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 5),
                Text(
                  report == null
                      ? 'Select a location to see the latest conditions.'
                      : '${report.location.label}  ·  Updated ${TimeOfDay.fromDateTime(report.observedAt).format(context)}',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          if (controller.notificationsEnabled && controller.primaryLocation != null)
            Tooltip(
              message: controller.notificationStatus,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Icon(Icons.notifications_active_outlined, color: theme.colorScheme.primary),
              ),
            ),
        ],
      ),
    );
  }
}

class LocationWeatherCard extends StatelessWidget {
  const LocationWeatherCard({
    super.key,
    required this.location,
    required this.report,
    required this.loading,
    required this.error,
    required this.isPrimary,
    required this.onRefresh,
    required this.onOpen,
    required this.onMakePrimary,
    required this.onRemove,
  });

  final WeatherLocation location;
  final WeatherReport? report;
  final bool loading;
  final String? error;
  final bool isPrimary;
  final VoidCallback onRefresh;
  final VoidCallback onOpen;
  final VoidCallback onMakePrimary;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        onTap: report == null ? onRefresh : onOpen,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: isPrimary ? theme.colorScheme.primary.withValues(alpha: 0.62) : theme.dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(location.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleLarge),
                        if (location.subtitle.isNotEmpty)
                          Text(location.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  if (isPrimary)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(Icons.push_pin_rounded, size: 15, color: theme.colorScheme.primary),
                    ),
                  PopupMenuButton<String>(
                    tooltip: 'Location options',
                    onSelected: (value) => value == 'primary' ? onMakePrimary() : onRemove(),
                    itemBuilder: (context) => [
                      if (!isPrimary) const PopupMenuItem(value: 'primary', child: Text('Set as primary')),
                      const PopupMenuItem(value: 'remove', child: Text('Remove location')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (report != null)
                Expanded(child: _WeatherCardContent(report: report!))
              else
                Expanded(
                  child: Center(
                    child: loading
                        ? const CircularProgressIndicator(strokeWidth: 2)
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(error == null ? Icons.cloud_outlined : Icons.cloud_off_outlined, color: theme.colorScheme.primary, size: 28),
                              const SizedBox(height: 8),
                              Text(error ?? 'Tap to load forecast', maxLines: 2, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                            ],
                          ),
                  ),
                ),
              if (report != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('OPEN FORECAST  →', style: TextStyle(fontFamily: 'monospace', fontSize: 9, color: theme.colorScheme.onSurfaceVariant)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeatherCardContent extends StatelessWidget {
  const _WeatherCardContent({required this.report});
  final WeatherReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        WeatherGlyph(code: report.weatherCode, size: 48),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('${report.temperature.round()}°', style: theme.textTheme.headlineLarge?.copyWith(fontSize: 45)),
              Text(report.condition, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 9),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                children: [
                  Text('H ${report.maximum.round()}°', style: theme.textTheme.bodySmall),
                  Text('L ${report.minimum.round()}°', style: theme.textTheme.bodySmall),
                  Text('${report.windSpeed.round()} km/h ${report.windCardinal}', style: theme.textTheme.bodySmall),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyLocations extends StatelessWidget {
  const _EmptyLocations({required this.onAdd, required this.onCurrent, required this.error});
  final VoidCallback onAdd;
  final VoidCallback onCurrent;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(30, 0, 30, 70),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.explore_outlined, size: 48, color: theme.colorScheme.primary),
              const SizedBox(height: 18),
              Text('Start with a place.', style: theme.textTheme.headlineMedium, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text('Search for a city or use your current location to build your forecast list.', textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(height: 1.45)),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.search_rounded), label: const Text('Search cities')),
                  OutlinedButton.icon(onPressed: onCurrent, icon: const Icon(Icons.my_location_rounded), label: const Text('Use my location')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavigationDrawer extends StatelessWidget {
  const _NavigationDrawer({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return NavigationDrawer(
      onDestinationSelected: (index) {
        Navigator.pop(context);
        if (index == 0) {
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SettingsScreen(controller: controller)));
        } else if (index == 1) {
          showDialog<void>(context: context, builder: (_) => AddLocationDialog(controller: controller));
        }
      },
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 26, 16, 22),
          child: Row(
            children: [
              BrandMark(color: theme.colorScheme.primary, size: 34),
              const SizedBox(width: 12),
              Text('PARCELWEATHER', style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, color: theme.colorScheme.primary)),
            ],
          ),
        ),
        NavigationDrawerDestination(icon: const Icon(Icons.tune_rounded), label: const Text('Settings')),
        NavigationDrawerDestination(icon: const Icon(Icons.add_location_alt_outlined), label: const Text('Add location')),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8), child: Divider()),
        ListTile(
          leading: ProfileAvatar(path: controller.avatarPath, radius: 19),
          title: Text(controller.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(controller.isGuest ? 'Guest session' : 'ParcelWeather account'),
        ),
        ListTile(
          leading: const Icon(Icons.logout_rounded),
          title: const Text('Sign out'),
          onTap: controller.signOut,
        ),
      ],
    );
  }
}

class AddLocationDialog extends StatefulWidget {
  const AddLocationDialog({super.key, required this.controller});
  final AppController controller;

  @override
  State<AddLocationDialog> createState() => _AddLocationDialogState();
}

class _AddLocationDialogState extends State<AddLocationDialog> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 320), () {
      widget.controller.searchLocations(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      child: SizedBox(
        width: screen.width < 560 ? screen.width - 36 : 510,
        height: screen.height * 0.78,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Add a location', style: theme.textTheme.headlineMedium?.copyWith(fontSize: 23))),
                  IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _search,
                autofocus: true,
                onChanged: _onChanged,
                decoration: const InputDecoration(
                  hintText: 'Search city or region',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: AnimatedBuilder(
                  animation: widget.controller,
                  builder: (context, _) {
                    if (widget.controller.searching) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                    if (widget.controller.searchResults.isNotEmpty) {
                      return ListView.separated(
                        itemCount: widget.controller.searchResults.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final location = widget.controller.searchResults[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.location_city_rounded, color: theme.colorScheme.primary),
                            title: Text(location.name),
                            subtitle: Text(location.subtitle.isEmpty ? location.country : location.subtitle),
                            trailing: const Icon(Icons.add_rounded),
                            onTap: () async {
                              await widget.controller.addLocation(location);
                              if (context.mounted) Navigator.pop(context);
                            },
                          );
                        },
                      );
                    }
                    final error = widget.controller.weatherErrors['search'];
                    return Center(
                      child: Text(
                        error ?? (_search.text.trim().length < 2 ? 'Enter at least two characters.' : 'No places found.'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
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
import 'dart:io';

import 'package:material_ui/material_ui.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, required this.color, this.size = 38});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: 0.65)),
          borderRadius: BorderRadius.circular(7),
          color: color.withValues(alpha: 0.08),
        ),
        child: Icon(Icons.wb_sunny_outlined, color: color, size: size * 0.56),
      );
}

class WeatherGlyph extends StatelessWidget {
  const WeatherGlyph({super.key, required this.code, this.size = 38, this.color});

  final int code;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Icon(
        _iconFor(code),
        size: size,
        color: color ?? Theme.of(context).colorScheme.primary,
      );

  static IconData _iconFor(int code) => switch (code) {
        0 => Icons.wb_sunny_rounded,
      1 || 2 => Icons.wb_cloudy_rounded,
        3 => Icons.cloud_rounded,
      45 || 48 => Icons.blur_on_rounded,
        51 || 53 || 55 || 56 || 57 || 61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => Icons.water_drop_rounded,
        71 || 73 || 75 || 77 || 85 || 86 => Icons.ac_unit_rounded,
        95 || 96 || 97 || 99 => Icons.thunderstorm_rounded,
        _ => Icons.cloud_outlined,
      };
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.path, this.radius = 22});

  final String? path;
  final double radius;

  @override
  Widget build(BuildContext context) {
    ImageProvider<Object>? image;
    if (path != null && (path!.startsWith('http://') || path!.startsWith('https://'))) {
      image = NetworkImage(path!);
    } else if (path != null) {
      final file = File(path!);
      if (file.existsSync()) image = FileImage(file);
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      backgroundImage: image,
      child: image == null ? Icon(Icons.person_outline_rounded, size: radius * 1.15) : null,
    );
  }
}

class SectionEyebrow extends StatelessWidget {
  const SectionEyebrow(this.label, {super.key, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        label.toUpperCase(),
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
}
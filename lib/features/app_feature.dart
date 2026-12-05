import 'package:flutter/material.dart';

/// One module of the app (Quran, Translation, Namaz Tracker, ...), shown as a
/// tile on the dashboard.
///
/// To add a module: build its screens in their own folder under
/// lib/features/, then add an [AppFeature] to [kFeatures] in registry.dart.
/// A feature without a [builder] is listed as "Coming soon".
class AppFeature {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;

  /// Opens the module's first screen. Null while the module is planned.
  final WidgetBuilder? builder;

  const AppFeature({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.builder,
  });

  bool get available => builder != null;
}

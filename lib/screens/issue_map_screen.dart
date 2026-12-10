import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/civic_report.dart';
import '../theme/app_theme.dart';
import '../widgets/report_widgets.dart';

const bool _googleMapsConfigured = bool.fromEnvironment(
  'GOOGLE_MAPS_CONFIGURED',
);

class IssueMapScreen extends StatelessWidget {
  const IssueMapScreen({
    super.key,
    required this.firebaseReady,
    required this.reports,
    required this.onReport,
  });

  final bool firebaseReady;
  final Stream<List<CivicReport>>? reports;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const Scaffold(
        appBar: _MapAppBar(),
        body: Padding(
          padding: EdgeInsets.all(20),
          child: SetupNotice(
            title: 'Connect Firebase to see civic reports',
            message:
                'The map displays community-submitted issue locations from '
                'the publicReports collection.',
            icon: Icons.map_outlined,
          ),
        ),
      );
    }

    return Scaffold(
      appBar: const _MapAppBar(),
      body: StreamBuilder<List<CivicReport>>(
        stream: reports,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: ErrorState(
                message: 'Could not load map reports: ${snapshot.error}',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final locatedReports = snapshot.data!
              .where(
                (report) =>
                    report.latitude != null && report.longitude != null,
              )
              .toList(growable: false);
          if (!_googleMapsConfigured) {
            return _MapSetupState(onReport: onReport);
          }

          return Stack(
            children: [
              GoogleMap(
                initialCameraPosition: const CameraPosition(
                  target: LatLng(27.7172, 85.3240),
                  zoom: 12,
                ),
                mapToolbarEnabled: false,
                myLocationButtonEnabled: false,
                markers: locatedReports.map(_markerFor).toSet(),
              ),
              Positioned(
                left: 16,
                right: 16,
                top: 16,
                child: SafeArea(
                  bottom: false,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.radar,
                          color: AppColors.turquoise,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${locatedReports.length} mapped community '
                            '${locatedReports.length == 1 ? 'issue' : 'issues'}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const Icon(
                          Icons.location_on,
                          color: AppColors.danger,
                          size: 18,
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Open',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Marker _markerFor(CivicReport report) {
    final hue = switch (report.status) {
      ReportStatus.resolved => BitmapDescriptor.hueGreen,
      _ => switch (report.severity) {
        IssueSeverity.high => BitmapDescriptor.hueRed,
        IssueSeverity.medium => BitmapDescriptor.hueOrange,
        IssueSeverity.low => BitmapDescriptor.hueAzure,
      },
    };
    return Marker(
      markerId: MarkerId(report.id),
      position: LatLng(report.latitude!, report.longitude!),
      icon: BitmapDescriptor.defaultMarkerWithHue(hue),
      infoWindow: InfoWindow(
        title: report.category.label,
        snippet: '${report.severity.label} priority · ${report.status.label}',
      ),
    );
  }
}

class _MapAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _MapAppBar();

  @override
  Widget build(BuildContext context) =>
      AppBar(title: const Text('Community issue map'));

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _MapSetupState extends StatelessWidget {
  const _MapSetupState({required this.onReport});

  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: ContentWidth(
          maxWidth: 520,
          child: EmptyState(
            icon: Icons.map_outlined,
            title: 'Map setup needed',
            message: kIsWeb
                ? 'Configure the Google Maps JavaScript API in web/index.html '
                    'and enable Maps JavaScript API in Google Cloud, then run '
                    'with --dart-define=GOOGLE_MAPS_CONFIGURED=true.'
                : 'Add a restricted Google Maps API key to your native app '
                    'configuration, then run with '
                    '--dart-define=GOOGLE_MAPS_CONFIGURED=true.',
            action: OutlinedButton.icon(
              onPressed: onReport,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Report an issue'),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../models/civic_report.dart';
import '../theme/app_theme.dart';
import '../widgets/report_widgets.dart';

class ReportDetailScreen extends StatelessWidget {
  const ReportDetailScreen({super.key, required this.report});

  final CivicReport report;

  @override
  Widget build(BuildContext context) {
    final visibleStatuses = ReportStatus.values
        .where((status) => status != ReportStatus.draft)
        .toList(growable: false);
    final currentStep = visibleStatuses.indexOf(report.status);
    return Scaffold(
      appBar: AppBar(title: const Text('Report status')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ContentWidth(
          maxWidth: 680,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (report.imageUrl case final imageUrl?)
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: AspectRatio(
                    aspectRatio: 16 / 10,
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const ColoredBox(
                            color: AppColors.surface,
                            child: Center(
                              child: Icon(
                                Icons.broken_image_outlined,
                                size: 40,
                              ),
                            ),
                          ),
                    ),
                  ),
                ),
              const SizedBox(height: 22),
              Text(
                report.category.label,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 11),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusChip(report.status),
                  SeverityChip(report.severity),
                ],
              ),
              const SizedBox(height: 20),
              SurfacePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Issue details',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      report.description,
                      style: const TextStyle(
                        color: AppColors.muted,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Recommended department',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      report.department,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    if (report.latitude != null &&
                        report.longitude != null) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Reported coordinates',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${report.latitude!.toStringAsFixed(5)}, '
                        '${report.longitude!.toStringAsFixed(5)}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
              if (report.status == ReportStatus.draft)
                const SetupNotice(
                  title: 'Saved for sync',
                  message:
                      'This report is safely stored on this device. It will '
                      'be sent to CivicAI when the app is online and connected '
                      'to Firebase.',
                  icon: Icons.sync,
                )
              else ...[
                Text(
                  'Status timeline',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                SurfacePanel(
                  child: Column(
                    children: visibleStatuses
                        .asMap()
                        .entries
                        .map(
                          (entry) => _TimelineStep(
                            status: entry.value,
                            isComplete: entry.key <= currentStep,
                            isLast: entry.key == visibleStatuses.length - 1,
                          ),
                        )
                        .toList(growable: false),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Status updates are supplied by the responsible authorities '
                  'when available.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.status,
    required this.isComplete,
    required this.isLast,
  });

  final ReportStatus status;
  final bool isComplete;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = isComplete ? AppColors.turquoise : AppColors.border;
    return IntrinsicHeight(
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                Icon(
                  isComplete ? Icons.check_circle : Icons.circle_outlined,
                  size: 18,
                  color: color,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: isComplete ? color : AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Padding(
            padding: EdgeInsets.only(
              top: 1,
              bottom: isLast ? 0 : 20,
            ),
            child: Text(
              status.label,
              style: TextStyle(
                color: isComplete ? Colors.white : AppColors.muted,
                fontWeight: isComplete ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

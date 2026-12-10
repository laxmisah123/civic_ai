import 'package:material_ui/material_ui.dart';

import '../models/civic_report.dart';
import '../widgets/report_widgets.dart';

class ReportHistoryScreen extends StatelessWidget {
  const ReportHistoryScreen({
    super.key,
    required this.firebaseReady,
    required this.reports,
    required this.drafts,
    required this.onReport,
    required this.onOpenReport,
  });

  final bool firebaseReady;
  final Stream<List<CivicReport>>? reports;
  final Stream<List<CivicReport>>? drafts;
  final VoidCallback onReport;
  final ValueChanged<CivicReport> onOpenReport;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Report history')),
      body: StreamBuilder<List<CivicReport>>(
        stream: drafts,
        builder: (context, draftSnapshot) {
          if (draftSnapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: ErrorState(
                message:
                    'Could not load offline reports: '
                    '${draftSnapshot.error}',
              ),
            );
          }
          final localDrafts = draftSnapshot.data ?? const <CivicReport>[];
          if (!firebaseReady) return _content(context, localDrafts);

          return StreamBuilder<List<CivicReport>>(
            stream: reports,
            builder: (context, reportSnapshot) {
              if (reportSnapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorState(
                    message:
                        'Could not load your reports: '
                        '${reportSnapshot.error}',
                  ),
                );
              }
              if (!reportSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return _content(context, [
                ...reportSnapshot.data!,
                ...localDrafts,
              ]);
            },
          );
        },
      ),
    );
  }

  Widget _content(BuildContext context, List<CivicReport> reports) {
    final items = [...reports]
      ..sort((a, b) {
        final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: EmptyState(
            icon: Icons.assignment_outlined,
            title: 'Your reports will appear here',
            message: firebaseReady
                ? 'Create a report to follow its review and resolution progress.'
                : 'Reports can be saved on this device while offline. '
                      'Connect Firebase to sync them across sessions.',
            action: FilledButton.icon(
              onPressed: onReport,
              icon: const Icon(Icons.add),
              label: const Text('Create a report'),
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
      itemCount: items.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) => ReportTile(
        report: items[index],
        onTap: () => onOpenReport(items[index]),
      ),
    );
  }
}

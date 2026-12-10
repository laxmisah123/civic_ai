import 'package:material_ui/material_ui.dart';

import '../models/civic_report.dart';
import '../theme/app_theme.dart';
import '../widgets/report_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.firebaseReady,
    required this.firebaseError,
    required this.reports,
    required this.drafts,
    required this.isOnline,
    required this.syncMessage,
    required this.onReport,
    required this.onMap,
    required this.onHistory,
    required this.onOpenReport,
  });

  final bool firebaseReady;
  final String? firebaseError;
  final Stream<List<CivicReport>>? reports;
  final Stream<List<CivicReport>>? drafts;
  final bool isOnline;
  final String? syncMessage;
  final VoidCallback onReport;
  final VoidCallback onMap;
  final VoidCallback onHistory;
  final ValueChanged<CivicReport> onOpenReport;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CivicReport>>(
      stream: reports,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <CivicReport>[];
        final resolved = items
            .where((report) => report.status == ReportStatus.resolved)
            .length;
        final active = items.length - resolved;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          child: ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _TopBar(onMap: onMap),
                const SizedBox(height: 26),
                if (!firebaseReady) ...[
                  SetupNotice(
                    title: 'Connect your CivicAI backend',
                    message:
                        firebaseError ??
                        'Firebase is not configured yet. Add your own '
                            'Firebase project settings to enable reports, AI, '
                            'and map data.',
                  ),
                  const SizedBox(height: 18),
                ],
                if (firebaseReady && !isOnline) ...[
                  const SetupNotice(
                    title: 'Offline mode',
                    message:
                        'New reports are saved on this device and will sync '
                        'when internet access returns. Gemini analysis needs '
                        'an internet connection.',
                    icon: Icons.cloud_off_outlined,
                  ),
                  const SizedBox(height: 18),
                ],
                if (syncMessage != null) ...[
                  SetupNotice(
                    title: 'Sync update',
                    message: syncMessage!,
                    icon: Icons.sync,
                  ),
                  const SizedBox(height: 18),
                ],
                if (drafts != null)
                  StreamBuilder<List<CivicReport>>(
                    stream: drafts,
                    builder: (context, snapshot) {
                      final count = snapshot.data?.length ?? 0;
                      if (count == 0) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: SetupNotice(
                          title: '$count report(s) waiting to sync',
                          message:
                              'Your drafts are stored on this device and '
                              'will upload when Firebase is available.',
                          icon: Icons.sync,
                        ),
                      );
                    },
                  ),
                _HeroCard(onReport: onReport),
                const SizedBox(height: 24),
                SectionHeading(
                  'Your impact',
                  action: 'View history',
                  onAction: onHistory,
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cardWidth = (constraints.maxWidth - 24) / 3;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _ImpactCard(
                          width: cardWidth,
                          value: firebaseReady && snapshot.hasData
                              ? '${items.length}'
                              : '—',
                          label: 'Reports',
                          icon: Icons.assignment_outlined,
                          color: AppColors.blue,
                        ),
                        _ImpactCard(
                          width: cardWidth,
                          value: firebaseReady && snapshot.hasData
                              ? '$resolved'
                              : '—',
                          label: 'Resolved',
                          icon: Icons.task_alt,
                          color: AppColors.success,
                        ),
                        _ImpactCard(
                          width: cardWidth,
                          value: firebaseReady && snapshot.hasData
                              ? '$active'
                              : '—',
                          label: 'In progress',
                          icon: Icons.hourglass_bottom,
                          color: AppColors.warning,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 26),
                SectionHeading('Quick actions'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.add_a_photo_outlined,
                        title: 'Report an issue',
                        subtitle: 'Photo + AI',
                        onTap: onReport,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.map_outlined,
                        title: 'Explore the map',
                        subtitle: 'Issues near you',
                        onTap: onMap,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                SectionHeading(
                  'Recent reports',
                  action: 'See all',
                  onAction: onHistory,
                ),
                const SizedBox(height: 12),
                if (!firebaseReady)
                  const EmptyState(
                    icon: Icons.forum_outlined,
                    title: 'Your community starts here',
                    message:
                        'Connect Firebase, then your submitted reports and '
                        'their progress will appear here.',
                  )
                else if (snapshot.hasError)
                  ErrorState(
                    message: 'Could not load reports: ${snapshot.error}',
                  )
                else if (!snapshot.hasData)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (items.isEmpty)
                  const EmptyState(
                    icon: Icons.lightbulb_outline,
                    title: 'No reports yet',
                    message:
                        'Spot something that needs attention? Send your first '
                        'CivicAI report.',
                  )
                else
                  ...items
                      .take(3)
                      .map(
                        (report) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ReportTile(
                            report: report,
                            onTap: () => onOpenReport(report),
                          ),
                        ),
                      ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onMap});

  final VoidCallback onMap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              colors: [AppColors.turquoise, AppColors.blue],
            ),
          ),
          child: const Icon(Icons.location_city, color: AppColors.navy),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CivicAI',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const Text(
                'NEPAL • COMMUNITY',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 10,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Open issue map',
          onPressed: onMap,
          icon: const Icon(Icons.map_outlined),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onReport});

  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF143D50), Color(0xFF172B4A), Color(0xFF18243A)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.turquoise.withValues(alpha: 0.22)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -14,
            top: -18,
            child: Icon(
              Icons.hub_outlined,
              size: 116,
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.turquoise.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Text(
                  'SMARTER CITIES, TOGETHER',
                  style: TextStyle(
                    color: AppColors.turquoise,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'See a problem?\nHelp make it better.',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.12,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Turn a photo into a clear civic report with AI.',
                style: TextStyle(color: Color(0xFFD4E2EF), height: 1.45),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onReport,
                icon: const Icon(Icons.add_a_photo_outlined, size: 19),
                label: const Text('Create a report'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ImpactCard extends StatelessWidget {
  const _ImpactCard({
    required this.width,
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
  });

  final double width;
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: SurfacePanel(
        padding: 14,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 19),
            const SizedBox(height: 12),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: AppColors.turquoise, size: 25),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

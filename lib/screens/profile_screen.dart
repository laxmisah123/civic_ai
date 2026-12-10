import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../widgets/report_widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.firebaseReady,
    required this.firebaseError,
    required this.onHistory,
    required this.onReport,
  });

  final bool firebaseReady;
  final String? firebaseError;
  final VoidCallback onHistory;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your CivicAI profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          ContentWidth(
            maxWidth: 680,
            child: _ProfileBody(
              firebaseReady: firebaseReady,
              firebaseError: firebaseError,
              onHistory: onHistory,
              onReport: onReport,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({
    required this.firebaseReady,
    required this.firebaseError,
    required this.onHistory,
    required this.onReport,
  });

  final bool firebaseReady;
  final String? firebaseError;
  final VoidCallback onHistory;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SurfacePanel(
          padding: 22,
          child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: AppColors.turquoise.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.person_outline,
                  color: AppColors.turquoise,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Community member',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Anonymous sign-in keeps setup simple',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (!firebaseReady)
          SetupNotice(
            title: 'Firebase is not connected',
            message:
                firebaseError ??
                'Connect your Firebase project to enable secure report '
                    'history and Gemini analysis.',
          )
        else
          const SetupNotice(
            title: 'Signed in with a private anonymous ID',
            message:
                'CivicAI creates an anonymous Firebase account when you '
                'first use a cloud feature. Your reports remain linked to '
                'that account on this installation.',
            icon: Icons.verified_user_outlined,
          ),
        const SizedBox(height: 20),
        _ProfileAction(
          icon: Icons.history,
          title: 'Report history',
          subtitle: 'Review updates on your submissions',
          onTap: onHistory,
        ),
        const SizedBox(height: 10),
        _ProfileAction(
          icon: Icons.add_a_photo_outlined,
          title: 'Report a civic issue',
          subtitle: 'Help your community take action',
          onTap: onReport,
        ),
        const SizedBox(height: 22),
        const Text(
          'CivicAI uses location only when you choose to attach it to a report.',
          style: TextStyle(color: AppColors.muted, height: 1.45, fontSize: 12),
        ),
      ],
    );
  }
}

class _ProfileAction extends StatelessWidget {
  const _ProfileAction({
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
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Icon(icon, color: AppColors.turquoise),
        title: Text(title),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
        onTap: onTap,
      ),
    );
  }
}

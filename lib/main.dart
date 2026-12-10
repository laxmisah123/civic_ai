import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'models/civic_report.dart';
import 'config/firebase_config.dart';
import 'screens/create_report_screen.dart';
import 'screens/home_screen.dart';
import 'screens/issue_map_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/report_detail_screen.dart';
import 'screens/report_history_screen.dart';
import 'services/local_report_store.dart';
import 'services/network_status_service.dart';
import 'services/report_repository.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  LocalReportStore? localStore;
  String? localStoreError;
  try {
    await Hive.initFlutter();
    final box = await Hive.openBox<Map>('pending_reports');
    localStore = LocalReportStore(box);
  } on HiveError catch (error) {
    localStoreError = 'Offline storage could not start: $error';
  } on MissingPluginException catch (error) {
    localStoreError = 'Offline storage is unavailable on this platform: $error';
  } on PlatformException catch (error) {
    localStoreError = 'Offline storage could not start: ${error.message}';
  }

  var firebaseReady = false;
  String? firebaseError = localStoreError;
  if (_supportsFirebase) {
    try {
      final options = CivicFirebaseConfig.options;
      if (kIsWeb && options == null) {
        firebaseError =
            'Add your Firebase web app values to firebase.env.json to '
            'enable cloud features. The dashboard and offline reports are '
            'available without them.';
      } else {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp(options: options);
        }
        firebaseReady = Firebase.apps.isNotEmpty;
      }
    } on FirebaseException catch (error) {
      firebaseError =
          'Firebase is not configured: ${error.message ?? error.code}';
    } on StateError catch (error) {
      firebaseError = error.message.toString();
    } on MissingPluginException {
      firebaseError =
          'Firebase plugins are unavailable for this build target. '
          'Use Android, iOS, or a supported browser.';
    } on PlatformException catch (error) {
      firebaseError = 'Firebase could not start: ${error.message}';
    }
  } else {
    firebaseError =
        'Cloud features are enabled for Android, iOS, and web. '
        'On a laptop, run the web target for Firebase and Google Maps.';
  }

  runApp(
    MyApp(
      firebaseReady: firebaseReady,
      firebaseError: firebaseError,
      localStore: localStore,
      networkStatus: NetworkStatusService(),
    ),
  );
}

bool get _supportsFirebase {
  if (kIsWeb) return true;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => true,
    _ => false,
  };
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    this.firebaseReady = false,
    this.firebaseError,
    this.localStore,
    this.networkStatus,
  });

  final bool firebaseReady;
  final String? firebaseError;
  final LocalReportStore? localStore;
  final NetworkStatusService? networkStatus;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CivicAI',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: MainNavigation(
        firebaseReady: firebaseReady,
        firebaseError: firebaseError,
        localStore: localStore,
        networkStatus: networkStatus ?? NetworkStatusService(),
      ),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({
    super.key,
    required this.firebaseReady,
    required this.firebaseError,
    required this.localStore,
    required this.networkStatus,
  });

  final bool firebaseReady;
  final String? firebaseError;
  final LocalReportStore? localStore;
  final NetworkStatusService networkStatus;

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.space_dashboard_outlined),
      selectedIcon: Icon(Icons.space_dashboard),
      label: 'Home',
    ),
    NavigationDestination(
      icon: Icon(Icons.map_outlined),
      selectedIcon: Icon(Icons.map),
      label: 'Map',
    ),
    NavigationDestination(
      icon: Icon(Icons.receipt_long_outlined),
      selectedIcon: Icon(Icons.receipt_long),
      label: 'Reports',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: 'Profile',
    ),
  ];

  late final ReportRepository? _repository;
  late final Stream<List<CivicReport>>? _myReports;
  late final Stream<List<CivicReport>>? _mapReports;
  late final Stream<List<CivicReport>>? _drafts;
  var _selectedIndex = 0;
  var _online = true;
  String? _syncMessage;
  bool _syncing = false;
  late final StreamSubscription<bool> _networkSubscription;

  bool get _appFirebaseReady =>
      widget.firebaseReady && widget.localStore != null;

  @override
  void initState() {
    super.initState();
    _repository = _appFirebaseReady
        ? ReportRepository(widget.localStore!)
        : null;
    _myReports = _repository?.watchMyReports();
    _mapReports = _repository?.watchMapReports();
    _drafts = widget.localStore?.watchDrafts();
    _refreshNetworkStatus();
    _networkSubscription = widget.networkStatus.changes.listen(
      _handleNetworkChange,
      onError: (Object error) {
        if (mounted) {
          setState(() => _syncMessage = 'Network monitor error: $error');
        }
      },
    );
  }

  @override
  void dispose() {
    unawaited(_networkSubscription.cancel());
    super.dispose();
  }

  Future<void> _refreshNetworkStatus() async {
    try {
      final online = await widget.networkStatus.hasNetwork;
      if (!mounted) return;
      setState(() => _online = online);
      if (online) await _syncPendingReports();
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _syncMessage = 'Network status unavailable: ${error.message}',
        );
      }
    } on MissingPluginException catch (error) {
      if (mounted) {
        setState(() => _syncMessage = 'Network status unavailable: $error');
      }
    }
  }

  void _handleNetworkChange(bool online) {
    if (!mounted) return;
    setState(() => _online = online);
    if (online) _syncPendingReports();
  }

  Future<void> _syncPendingReports() async {
    final repository = _repository;
    if (!_appFirebaseReady || repository == null || _syncing) return;
    setState(() => _syncing = true);
    try {
      final count = await repository.syncPendingReports();
      if (mounted && count > 0) {
        setState(() => _syncMessage = '$count offline report(s) synced.');
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _syncMessage =
              'Reports are saved locally; cloud sync failed: '
              '${error.message ?? error.code}',
        );
      }
    } on MissingPluginException catch (error) {
      if (mounted) {
        setState(() => _syncMessage = 'Cloud sync unavailable: $error');
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _syncMessage =
              'Reports are saved locally; cloud sync failed: ${error.message}',
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _openReportComposer() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => CreateReportScreen(
          firebaseReady: widget.firebaseReady,
          localStore: widget.localStore,
          repository: _repository,
          networkStatus: widget.networkStatus,
        ),
      ),
    );
  }

  void _openReport(CivicReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ReportDetailScreen(report: report),
      ),
    );
  }

  List<Widget> get _pages => [
    HomeScreen(
      firebaseReady: _appFirebaseReady,
      firebaseError: widget.localStore == null && widget.firebaseReady
          ? 'Local offline storage is unavailable; report submission is disabled.'
          : widget.firebaseError,
      reports: _myReports,
      drafts: _drafts,
      isOnline: _online,
      syncMessage: _syncMessage,
      onReport: _openReportComposer,
      onMap: () => setState(() => _selectedIndex = 1),
      onHistory: () => setState(() => _selectedIndex = 2),
      onOpenReport: _openReport,
    ),
    IssueMapScreen(
      firebaseReady: _appFirebaseReady,
      reports: _mapReports,
      onReport: _openReportComposer,
    ),
    ReportHistoryScreen(
      firebaseReady: _appFirebaseReady,
      reports: _myReports,
      drafts: _drafts,
      onReport: _openReportComposer,
      onOpenReport: _openReport,
    ),
    ProfileScreen(
      firebaseReady: _appFirebaseReady,
      firebaseError: widget.firebaseError,
      onHistory: () => setState(() => _selectedIndex = 2),
      onReport: _openReportComposer,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wideLayout = constraints.maxWidth >= 820;
        return Scaffold(
          body: SafeArea(
            child: Row(
              children: [
                if (wideLayout)
                  NavigationRail(
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: (index) =>
                        setState(() => _selectedIndex = index),
                    labelType: constraints.maxWidth >= 1100
                        ? NavigationRailLabelType.all
                        : NavigationRailLabelType.selected,
                    destinations: const [
                      NavigationRailDestination(
                        icon: Icon(Icons.space_dashboard_outlined),
                        selectedIcon: Icon(Icons.space_dashboard),
                        label: Text('Home'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.map_outlined),
                        selectedIcon: Icon(Icons.map),
                        label: Text('Map'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.receipt_long_outlined),
                        selectedIcon: Icon(Icons.receipt_long),
                        label: Text('Reports'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.person_outline),
                        selectedIcon: Icon(Icons.person),
                        label: Text('Profile'),
                      ),
                    ],
                  ),
                Expanded(
                  child: IndexedStack(index: _selectedIndex, children: pages),
                ),
              ],
            ),
          ),
          bottomNavigationBar: wideLayout
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (index) =>
                      setState(() => _selectedIndex = index),
                  destinations: _destinations,
                ),
          floatingActionButton: FloatingActionButton.extended(
            key: const ValueKey('new_report_button'),
            onPressed: _openReportComposer,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Report'),
          ),
        );
      },
    );
  }
}

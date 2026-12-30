import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/device_provider.dart';
import 'providers/lamp_provider.dart';
import 'providers/monitoring_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/device_settings_screen.dart';
import 'screens/lamp_control_screen.dart';
import 'screens/monitoring_screen.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SaungSmartMonitoringApp());
}

class SaungSmartMonitoringApp extends StatelessWidget {
  const SaungSmartMonitoringApp({
    super.key,
    this.deviceProvider,
  });

  /// Optional pre-built [DeviceProvider] for dependency injection in tests.
  final DeviceProvider? deviceProvider;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<DeviceProvider>(
          create: (_) => (deviceProvider ?? DeviceProvider())..initialize(),
        ),
        ChangeNotifierProxyProvider<DeviceProvider, MonitoringProvider>(
          create: (_) => MonitoringProvider(),
          update: (_, device, monitoring) =>
              (monitoring ?? MonitoringProvider())..syncWithDevice(device),
        ),
        ChangeNotifierProxyProvider<DeviceProvider, LampProvider>(
          create: (_) => LampProvider(),
          update: (_, device, lamp) =>
              (lamp ?? LampProvider())..syncWithDevice(device),
        ),
      ],
      child: MaterialApp(
        title: 'Saung Smart Monitoring',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const MainNavigationShell(),
      ),
    );
  }
}

/// Root navigation shell hosting the 4 main pages of Saung Smart Monitoring.
class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _selectedIndex = 0;

  static const List<String> _titles = [
    'Saung Smart Monitoring',
    'Monitoring Listrik',
    'Kontrol Lampu',
    'Pengaturan Perangkat',
  ];

  void _selectTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(onNavigateToTab: _selectTab),
      const MonitoringScreen(),
      const LampControlScreen(),
      const DeviceSettingsScreen(),
    ];

    final isWide = MediaQuery.sizeOf(context).width >= 760;

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
      ),
      body: Row(
        children: [
          if (isWide)
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _selectTab,
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: Text('Dashboard'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.show_chart_rounded),
                  selectedIcon: Icon(Icons.show_chart_rounded),
                  label: Text('Monitoring'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.lightbulb_outline_rounded),
                  selectedIcon: Icon(Icons.lightbulb_rounded),
                  label: Text('Lampu'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: Text('Perangkat'),
                ),
              ],
            ),
          Expanded(
            child: IndexedStack(
              index: _selectedIndex,
              children: pages,
            ),
          ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _selectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: 'Dashboard',
                ),
                NavigationDestination(
                  icon: Icon(Icons.show_chart_rounded),
                  selectedIcon: Icon(Icons.show_chart_rounded),
                  label: 'Monitoring',
                ),
                NavigationDestination(
                  icon: Icon(Icons.lightbulb_outline_rounded),
                  selectedIcon: Icon(Icons.lightbulb_rounded),
                  label: 'Lampu',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: 'Perangkat',
                ),
              ],
            ),
    );
  }
}

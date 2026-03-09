import 'package:flutter/material.dart';
import 'package:flutter_device_apps/flutter_device_apps.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppListScreen extends StatefulWidget {
  const AppListScreen({super.key});

  @override
  State<AppListScreen> createState() => _AppListScreenState();
}

class _AppListScreenState extends State<AppListScreen> {
  List<AppInfo> _allApps = [];
  List<AppInfo> _filteredApps = [];
  Set<String> _lockedAppPackages = {}; // Set is faster than List for lookups O(1)
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAppsData();
    _searchController.addListener(_filterApps);
  }

  Future<void> _loadAppsData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String> savedLockedApps = prefs.getStringList('locked_apps') ?? [];

    List<AppInfo> apps = await FlutterDeviceApps.listApps(
      includeIcons: true,
      includeSystem: true,
      onlyLaunchable: true,
    );

    apps.sort((a, b) => (a.appName ?? '').toLowerCase().compareTo((b.appName ?? '').toLowerCase()));

    setState(() {
      _allApps = apps;
      _filteredApps = apps;
      _lockedAppPackages = savedLockedApps.toSet();
      _isLoading = false;
    });
  }

  void _filterApps() {
    String query = _searchController.text.toLowerCase();
    setState(() {
      _filteredApps = _allApps.where((app) {
        return (app.appName ?? '').toLowerCase().contains(query);
      }).toList();
    });
  }

  Future<void> _toggleAppLock(String packageName, bool lock) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      lock ? _lockedAppPackages.add(packageName) : _lockedAppPackages.remove(packageName);
    });
    await prefs.setStringList('locked_apps', _lockedAppPackages.toList());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Locked Apps', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Elegant Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search apps...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey.withOpacity(0.1),
              ),
            ),
          ),
          
          // App List
          Expanded(
            child: _isLoading 
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  itemCount: _filteredApps.length,
                  itemBuilder: (context, index) {
                    AppInfo app = _filteredApps[index];
                    String appName = app.appName ?? 'Unknown App';
                    String packageName = app.packageName ?? 'unknown.package';
                    bool isLocked = _lockedAppPackages.contains(packageName);

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      leading: CircleAvatar(
                        backgroundColor: Colors.transparent,
                        backgroundImage: app.iconBytes != null ? MemoryImage(app.iconBytes!) : null,
                        child: app.iconBytes == null ? const Icon(Icons.android) : null,
                      ),
                      title: Text(appName, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(packageName, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      trailing: Switch(
                        activeColor: Theme.of(context).colorScheme.primary,
                        value: isLocked,
                        onChanged: (value) {
                          if (packageName != 'unknown.package') {
                            _toggleAppLock(packageName, value);
                          }
                        },
                      ),
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }
}
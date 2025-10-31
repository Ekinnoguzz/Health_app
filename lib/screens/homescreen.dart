import 'dart:async';
import 'package:flutter/material.dart';
import 'package:grouped_list/grouped_list.dart';
import 'package:healt_application_1/database/databaseservice.dart';
import 'package:healt_application_1/models/activity.dart';
import 'package:healt_application_1/utils.dart';
import 'package:intl/intl.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // UI state
  TextEditingController controller = TextEditingController();
  String dropdownValue = "Weight";
  String selectedTab = "All";

  // theme colors
  final Color backgroundGreen = const Color(0xFF0F9D58);
  final Color headerGreen = const Color(0xFF137A3F);
  final Color accent = const Color(0xFFEF5350);

  // Step counter state
  StreamSubscription<StepCount>? _stepSub;
  bool _stepSupported = true;
  int _todaySteps = 0;
  int? _baselineToday;

  @override
  void initState() {
    super.initState();
    _initStepCounting();
  }

  @override
  void dispose() {
    _stepSub?.cancel();
    controller.dispose();
    super.dispose();
  }

  Future<void> _initStepCounting() async {
    // Request activity recognition permission on Android
    final status = await Permission.activityRecognition.request();
    if (!status.isGranted) {
      setState(() => _stepSupported = false);
      return;
    }
    try {
      _stepSub = Pedometer.stepCountStream.listen(_onStepEvent, onError: (e) {
        setState(() => _stepSupported = false);
      });
    } catch (_) {
      setState(() => _stepSupported = false);
    }
  }

  String _todayKey(DateTime d) => 'baseline_${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  Future<void> _onStepEvent(StepCount event) async {
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    final key = _todayKey(now);

    int? baseline = prefs.getInt(key);
    if (baseline == null) {
      baseline = event.steps;
      await prefs.setInt(key, baseline);
    }
    final stepsToday = event.steps - baseline;
    if (stepsToday < 0) {
      // handle sensor reset (reboot): reset baseline
      await prefs.setInt(key, event.steps);
      setState(() {
        _baselineToday = event.steps;
        _todaySteps = 0;
      });
      return;
    }
    setState(() {
      _baselineToday = baseline;
      _todaySteps = stepsToday;
    });
  }

  Widget buildTab(String text) {
    final bool selected = selectedTab == text;
    return GestureDetector(
      onTap: () => setState(() => selectedTab = text),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
          border: selected ? Border.all(color: Colors.white24) : null,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 16,
            color: selected ? headerGreen : Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  openAddDialog(BuildContext context) {
    return showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          child: StatefulBuilder(builder: (context, stateSetter) {
            return Container(
              height: 240,
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text("Add Activity", style: textStyle(20, headerGreen, FontWeight.w800)),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      SizedBox(
                        width: 140,
                        height: 44,
                        child: TextFormField(
                          controller: controller,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: textStyle(16, Colors.black, FontWeight.w500),
                          decoration: InputDecoration(
                            hintText: dropdownValue == "Weight"
                                ? "In kg"
                                : dropdownValue == "Height"
                                    ? "In cm"
                                    : "In ml",
                            border: const OutlineInputBorder(),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                          ),
                        ),
                      ),
                      DropdownButton<String>(
                        value: dropdownValue,
                        onChanged: (String? value) {
                          if (value == null) return;
                          stateSetter(() => dropdownValue = value);
                        },
                        items: ["Weight", "Height", "Water"]
                            .map((e) => DropdownMenuItem(
                                  value: e,
                                  child: Text(e, style: textStyle(16, Colors.black, FontWeight.w600)),
                                ))
                            .toList(),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () {
                          controller.clear();
                          Navigator.pop(context);
                        },
                        child: Text("Cancel", style: textStyle(16, Colors.black54, FontWeight.w600)),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () async {
                          final raw = controller.text.trim();
                          if (raw.isEmpty) return;
                          await DatabaseService.instance.addActivity({
                            DatabaseService.type: dropdownValue,
                            DatabaseService.data: double.tryParse(raw) ?? 0.0,
                            DatabaseService.date: DateTime.now().toUtc().toIso8601String(),
                          });
                          controller.clear();
                          if (mounted) {
                            Navigator.pop(context);
                            setState(() {});
                          }
                        },
                        icon: const Icon(Icons.check, color: Colors.white),
                        label: Text("Add", style: textStyle(16, Colors.white, FontWeight.w700)),
                      ),
                    ],
                  )
                ],
              ),
            );
          }),
        );
      },
    );
  }

  Widget header() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [headerGreen, backgroundGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 28,
            backgroundColor: Colors.white,
            child: Icon(Icons.favorite, color: Colors.redAccent, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text("Health Tracker", style: textStyle(22, Colors.white, FontWeight.w800)),
              const SizedBox(height: 4),
              Text("Track your measurements", style: textStyle(12, Colors.white70, FontWeight.w500)),
            ]),
          ),
          IconButton(
            onPressed: () => openAddDialog(context),
            icon: const Icon(Icons.add_box_outlined, color: Colors.white),
          )
        ],
      ),
    );
  }

  Widget emptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          const Icon(Icons.bar_chart, size: 64, color: Colors.white24),
          const SizedBox(height: 12),
          Text("No activities yet", style: textStyle(18, Colors.white70, FontWeight.w600)),
          const SizedBox(height: 8),
          Text("Tap + to add your first measurement", style: textStyle(14, Colors.white54, FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _stepsCard() {
    const int goal = 10000;
    final double progress = (_todaySteps / goal).clamp(0.0, 1.0);
    final supported = _stepSupported;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 6.0),
      child: Card(
        color: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 12.0),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: headerGreen.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.directions_walk, color: Colors.green, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Steps today', style: textStyle(14, headerGreen, FontWeight.w800)),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: supported ? progress : 0.0,
                    color: headerGreen,
                    backgroundColor: Colors.grey[200],
                    minHeight: 6,
                  ),
                ]),
              ),
              const SizedBox(width: 12),
              Text(supported ? '$_todaySteps' : 'N/A', style: textStyle(16, Colors.black87, FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _waterCard(List<Activity> activityList) {
    final nowLocal = DateTime.now().toLocal();
    double waterTotal = 0.0;
    for (final a in activityList) {
      if (a.type.toLowerCase() == 'water') {
        final dt = DateTime.tryParse(a.date)?.toLocal() ?? DateTime.now();
        if (dt.year == nowLocal.year && dt.month == nowLocal.month && dt.day == nowLocal.day) {
          waterTotal += double.tryParse(a.data) ?? 0.0;
        }
      }
    }
    const double waterGoal = 2000.0; // ml
    final double waterProgress = (waterTotal / waterGoal).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 6.0),
      child: Card(
        color: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: headerGreen.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.local_drink, color: Colors.blueAccent, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Water today', style: textStyle(14, headerGreen, FontWeight.w800)),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: waterProgress,
                    color: headerGreen,
                    backgroundColor: Colors.grey[200],
                    minHeight: 6,
                  ),
                ]),
              ),
              const SizedBox(width: 12),
              Text('${waterTotal.toInt()} ml', style: textStyle(14, Colors.black54, FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundGreen,
      floatingActionButton: FloatingActionButton(
        backgroundColor: accent,
        onPressed: () => openAddDialog(context),
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          children: [
            header(),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                buildTab("All"),
                buildTab("Weight"),
                buildTab("Height"),
                buildTab("Water"),
                buildTab("Steps"),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text("Today", style: textStyle(12, Colors.white70, FontWeight.w600)),
                )
              ]),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: DatabaseService.instance.getActivities(selectedTab == 'Steps' ? 'All' : selectedTab),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator(color: Colors.white));
                    }

                    final data = snapshot.data!;
                    final List<Activity> activityList = List.generate(
                      data.length,
                      (index) {
                        final row = data[index];
                        final idRaw = row[DatabaseService.columnid];
                        final id = idRaw is int ? idRaw : int.tryParse(idRaw?.toString() ?? '') ?? 0;
                        final date = row[DatabaseService.date]?.toString() ?? '';
                        final rawData = row[DatabaseService.data];
                        final dataStr = rawData == null ? '' : rawData.toString();
                        final type = row[DatabaseService.type]?.toString() ?? '';
                        return Activity(id, date, dataStr, type);
                      },
                      growable: true,
                    );

                    // Top summary cards
                    final List<Widget> summaryCards = [];
                    if (selectedTab == 'All' || selectedTab == 'Steps') {
                      summaryCards.add(_stepsCard());
                    }
                    if (selectedTab == 'All' || selectedTab == 'Water') {
                      summaryCards.add(_waterCard(activityList));
                    }

                    // When Steps tab selected, show steps card even if no DB data
                    if (selectedTab == 'Steps' && summaryCards.isNotEmpty) {
                      return ListView(
                        physics: const BouncingScrollPhysics(),
                        children: summaryCards,
                      );
                    }

                    // If no activities to show, show summaries (if any) then empty state
                    if (activityList.isEmpty) {
                      return ListView(
                        children: [
                          ...summaryCards,
                          if (summaryCards.isEmpty) emptyState(),
                        ],
                      );
                    }

                    return Column(
                      children: [
                        ...summaryCards,
                        Expanded(
                          child: GroupedListView<Activity, String>(
                            elements: activityList,
                            shrinkWrap: true,
                            physics: const BouncingScrollPhysics(),
                            groupBy: (Activity activity) {
                              final dt = DateTime.parse(activity.date).toLocal();
                              return DateFormat.MMMd().format(dt);
                            },
                            groupHeaderBuilder: (Activity activity) {
                              final dt = DateTime.parse(activity.date).toLocal();
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
                                child: Text(
                                  DateFormat.MMMd().format(dt),
                                  style: textStyle(14, Colors.white70, FontWeight.w700),
                                ),
                              );
                            },
                            itemBuilder: (context, activity) {
                              final dt = DateTime.parse(activity.date).toLocal();
                              return Card(
                                color: Colors.white,
                                elevation: 3,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  leading: Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: Colors.grey[200],
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Center(
                                      child: Icon(
                                        activity.type.toLowerCase() == 'weight'
                                            ? Icons.monitor_weight
                                            : activity.type.toLowerCase() == 'height'
                                                ? Icons.height
                                                : Icons.local_drink,
                                        color: headerGreen,
                                      ),
                                    ),
                                  ),
                                  title: Text('${activity.type}', style: textStyle(16, headerGreen, FontWeight.w800)),
                                  subtitle: Text(
                                    '${activity.data} • ${DateFormat.Hm().format(dt)}',
                                    style: textStyle(13, Colors.black54, FontWeight.w600),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                    onPressed: () async {
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder: (c) => AlertDialog(
                                          title: const Text('Delete entry'),
                                          content: const Text('Are you sure you want to delete this entry?'),
                                          actions: [
                                            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                                            TextButton(
                                              onPressed: () => Navigator.pop(c, true),
                                              child: const Text('Delete', style: TextStyle(color: Colors.red)),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirm == true) {
                                        await DatabaseService.instance.deleteActivity(activity.id);
                                        if (mounted) setState(() {});
                                      }
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


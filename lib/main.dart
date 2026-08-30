import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Entry point. Every Flutter app starts here.
void main() {
  runApp(const SoberStreakApp());
}

/// Root widget: sets up the app-wide theme and points to the home screen.
class SoberStreakApp extends StatelessWidget {
  const SoberStreakApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sober Streak',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF2E7D6B), // calm teal/green
        brightness: Brightness.light,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF2E7D6B),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      themeMode: ThemeMode.system,
      home: const SobrietyHomePage(),
    );
  }
}

// The key shared_preferences stores the start date/time under.
const String _prefsKey = 'sobriety_start_millis';

/// Every milestone we celebrate, in ascending order of days sober.
class Milestone {
  final int days;
  final String label;
  const Milestone(this.days, this.label);
}

const List<Milestone> milestones = [
  Milestone(1, '24 hours'),
  Milestone(3, '3 days'),
  Milestone(7, '1 week'),
  Milestone(14, '2 weeks'),
  Milestone(30, '1 month'),
  Milestone(60, '2 months'),
  Milestone(90, '3 months'),
  Milestone(180, '6 months'),
  Milestone(365, '1 year'),
];

class SobrietyHomePage extends StatefulWidget {
  const SobrietyHomePage({super.key});

  @override
  State<SobrietyHomePage> createState() => _SobrietyHomePageState();
}

class _SobrietyHomePageState extends State<SobrietyHomePage> {
  DateTime? _startDate;
  bool _loading = true;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _loadStartDate();
    // Refresh the on-screen counter once a minute. We don't need
    // second-by-second precision for a "days sober" display, and this
    // keeps the widget rebuild cheap.
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _loadStartDate() async {
    final prefs = await SharedPreferences.getInstance();
    final millis = prefs.getInt(_prefsKey);
    setState(() {
      _startDate =
          millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
      _loading = false;
    });
  }

  Future<void> _saveStartDate(DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsKey, date.millisecondsSinceEpoch);
    setState(() => _startDate = date);
  }

  Future<void> _clearStartDate() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    setState(() => _startDate = null);
  }

  /// Lets the person choose when their sobriety started: right now, or a
  /// date in the past if they're logging a streak that already began.
  Future<void> _pickStartDate() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.play_circle_outline),
              title: const Text('Start counting from right now'),
              onTap: () => Navigator.pop(context, 'now'),
            ),
            ListTile(
              leading: const Icon(Icons.calendar_month_outlined),
              title: const Text('Choose a date I already started on'),
              onTap: () => Navigator.pop(context, 'past'),
            ),
          ],
        ),
      ),
    );

    if (choice == 'now') {
      await _saveStartDate(DateTime.now());
    } else if (choice == 'past') {
      if (!mounted) return;
      final now = DateTime.now();
      final date = await showDatePicker(
        context: context,
        initialDate: now,
        firstDate: DateTime(now.year - 5),
        lastDate: now,
      );
      if (date == null || !mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
      );
      if (time == null) return;
      await _saveStartDate(
        DateTime(date.year, date.month, date.day, time.hour, time.minute),
      );
    }
  }

  /// Resetting a streak is a big deal, so we confirm before clearing it.
  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset your streak?'),
        content: const Text(
          "This clears your start date. It's here if you need it — "
          "a reset isn't a failure, it's just today, day one, again.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _clearStartDate();
      if (mounted) _pickStartDate();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Sober Streak')),
      body: SafeArea(
        child: _startDate == null ? _buildEmptyState() : _buildTracker(),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.local_florist_outlined, size: 72),
            const SizedBox(height: 16),
            const Text(
              "Let's set your start date",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _pickStartDate,
              child: const Text('Get started'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTracker() {
    final elapsed = DateTime.now().difference(_startDate!);
    final days = elapsed.inDays;
    final hours = elapsed.inHours % 24;
    final achieved = milestones.where((m) => days >= m.days).length;
    Milestone? nextMilestone;
    for (final m in milestones) {
      if (days < m.days) {
        nextMilestone = m;
        break;
      }
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: Column(
            children: [
              Text(
                '$days',
                style: const TextStyle(
                  fontSize: 72,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                days == 1 ? 'day sober' : 'days sober',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                '+ $hours ${hours == 1 ? 'hour' : 'hours'}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (nextMilestone != null)
          Center(
            child: Text(
              '${nextMilestone.days - days} days to your next milestone '
              '(${nextMilestone.label})',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
        const SizedBox(height: 32),
        Text(
          'Milestones ($achieved/${milestones.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        ...milestones.map((m) {
          final done = days >= m.days;
          return ListTile(
            leading: Icon(
              done ? Icons.check_circle : Icons.radio_button_unchecked,
              color: done ? Theme.of(context).colorScheme.primary : null,
            ),
            title: Text(m.label),
            dense: true,
          );
        }),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: _pickStartDate,
          icon: const Icon(Icons.edit_calendar_outlined),
          label: const Text('Edit start date'),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: _confirmReset,
          icon: const Icon(Icons.refresh),
          label: const Text('Reset streak'),
        ),
      ],
    );
  }
}

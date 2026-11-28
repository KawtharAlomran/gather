import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:gather/Pages/location_preference_screen.dart';
import 'package:gather/shared_widgets/app_button.dart';
import 'package:gather/shared_widgets/app_card.dart';
import 'package:gather/models/gathering_model.dart';
import '../data/repositories/preference_repository.dart';
import '../models/preference_model.dart';
import '../models/gathering_model.dart';

class TimePreferenceScreen extends StatefulWidget {
  final Gathering gathering;
  final bool returnToDetails;

  const TimePreferenceScreen({
    super.key,
    required this.gathering,
    this.returnToDetails = false,
  });

  factory TimePreferenceScreen.fromGatheringModel({
  Key? key,
  required GatheringModel gathering,
  bool returnToDetails = false,
  }) {
  return TimePreferenceScreen(
    key: key,
    returnToDetails: returnToDetails,
      gathering: Gathering(
        id: gathering.id,
        title: gathering.title,
        creatorEmail: '',
        participantIds: gathering.participantIds,
        startDate: gathering.startDate,
        endDate: gathering.endDate,
        minBudget: gathering.minBudget,
        maxBudget: gathering.maxBudget,
        activities: gathering.activities,
      ),
    );
  }


  @override
  State<TimePreferenceScreen> createState() =>
      _TimePreferenceScreenState();
}

class _TimePreferenceScreenState
    extends State<TimePreferenceScreen> {
  DateTime? selectedDay; // The currently selected day in the calendar

  // Stores the selected time for each date

  final Set<DateTime> selectedDates = {};
  final Map<DateTime, String> selectedTimes = {};
  final Set<String> selectedActivities = {};
  bool isLoading = true;

  List<String> get activities =>
      widget.gathering.activities;

  late DateTime firstCalendarDay;
  late DateTime lastCalendarDay;
  late DateTime focusedDay;

  DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  Future<void> _loadSavedPreferences() async {
    final saved =
        await FirebasePreferenceRepository().getMyPreferences(gatheringId: widget.gathering.id);

    if (!mounted) return;

    if (saved != null) {
      final validDates = saved.dates
        .map(_dateOnly)
        .where((date) => !date.isBefore(firstCalendarDay) && !date.isAfter(lastCalendarDay))
        .toList();

      setState(() {
        selectedDates
          ..clear()
          ..addAll(validDates);

        selectedTimes.clear();
        for (final entry in saved.times.entries) {
          final date = DateTime(
            entry.key.year,
            entry.key.month,
            entry.key.day,
          );

          if (validDates.any((validDate) => isSameDay(validDate, date))) {
            selectedTimes[date] = entry.value;
          }
        }

        selectedActivities
          ..clear()
          ..addAll(saved.activities);

      });
    }

    setState(() {
      isLoading = false;
    });
    debugPrint('Saved preferences: $saved');
  }

  @override
  void initState() {
    super.initState();

    firstCalendarDay = _dateOnly(
      widget.gathering.startDate ?? DateTime.now(),
    );

    lastCalendarDay = _dateOnly(
      widget.gathering.endDate ??
          firstCalendarDay.add(const Duration(days: 365)),
    );

    // Always start inside the valid calendar range.
    focusedDay = firstCalendarDay;

    _loadSavedPreferences();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: const Text(
          'My Preferences',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // date selection
              AppCard(
                padding: const EdgeInsets.all(8),
                child: TableCalendar(
                  firstDay: firstCalendarDay,

                  lastDay: lastCalendarDay,

                  focusedDay: focusedDay,

                  calendarFormat: CalendarFormat.month,

                  availableCalendarFormats: const {
                    CalendarFormat.month: 'Month',
                  },

                  selectedDayPredicate: (day) {
                    return selectedDates.any(
                      (date) => isSameDay(date, day),
                    );
                  },

                  onDaySelected: (day, newFocusedDay) {
                    setState(() {
                      focusedDay = newFocusedDay;

                      DateTime? existingDate;

                      for (final date in selectedDates) {
                        if (isSameDay(date, day)) {
                          existingDate = date;
                          break;
                        }
                      }

                      if (existingDate != null) {
                        selectedDates.remove(existingDate);
                        selectedTimes.remove(existingDate);
                      } else {
                        selectedDates.add(_dateOnly(day));
                        selectedTimes[_dateOnly(day)] = 'Afternoon';
                      }

                      selectedDay = day;
                    });
                  },
                )
              ),

              const SizedBox(height: 16),

              // Show the selected dates and their preferred times
              // Only show this section if there are selected dates
              if (selectedDates.isNotEmpty) ...[
                Text(
                  'Tap a date to edit preferences',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 8),

                ..._buildDatePreferenceCards(),
              ],

              const SizedBox(height: 16),

              // activity selection
              Text(
                'Preferred Activities',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 8),

              // Wrap the activities in a Wrap widget to allow for multiple lines
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: activities.map((activity) {
                  final isSelected =
                      selectedActivities.contains(activity);

                  // Use ChoiceChip for each activity
                  // When selected, add to selectedActivities; 
                  // when deselected, remove from selectedActivities
                  return ChoiceChip(
                    label: Text(activity),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          selectedActivities.add(activity);
                        } else {
                          selectedActivities.remove(activity);
                        }
                      });
                    },
                  );
                }).toList(),
              ),

              const SizedBox(height: 32),


              AppButton(
                text: 'Next',
                onPressed: isLoading || selectedDates.isEmpty
                    ? null
                    : () async {
                        final saved = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LocationPreferenceScreen(
                              gathering: widget.gathering,
                              returnToDetails: widget.returnToDetails,
                              selectedDates: selectedDates.toList(),
                              selectedTimes: selectedTimes,
                              selectedActivities:
                                  selectedActivities.toList(),
                            ),
                          ),
                        );
                        if (saved == true && mounted && widget.returnToDetails) Navigator.pop(context, true);
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  // Helper method to build a list of date preference cards based on selected dates
  List<Widget> _buildDatePreferenceCards() {
    final dates = selectedDates.toList()
      ..sort((a, b) => a.compareTo(b));

    return dates.map((date) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _formatDate(date),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 6),

              const Text('Preferred Time'),

              const SizedBox(height: 8),
              
              // Row of time selection buttons for the selected date
              Row(
                children: [
                  _timeButton(
                    date: date,
                    title: 'Morning',
                    subtitle: '8 AM – 12 PM',
                  ),
                  const SizedBox(width: 8),
                  _timeButton(
                    date: date,
                    title: 'Afternoon',
                    subtitle: '12 PM – 5 PM',
                  ),
                  const SizedBox(width: 8),
                  _timeButton(
                    date: date,
                    title: 'Evening',
                    subtitle: '5 PM – 10 PM',
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }).toList();
  }
  
  // Helper method to create a time selection button
  Widget _timeButton({
    required DateTime date,
    required String title,
    required String subtitle,
  }) {
    final isSelected = selectedTimes[date] == title;

    // Use the selectedTimes map to determine if this button is selected for the given date
    // When tapped, update the selected time for that date in the map
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            selectedTimes[date] = title;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: 12,
            horizontal: 4,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? Theme.of(context).colorScheme.secondary
                : Colors.transparent,
            border: Border.all(
              color: Theme.of(context).colorScheme.outline,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : null,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: isSelected ? Colors.white : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Helper method to format a DateTime object into a readable string
  String _formatDate(DateTime date) {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    // List of month names for formatting
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    
    // Return a formatted string like "Monday, January 1"
    return '${weekdays[date.weekday - 1]}, '
        '${months[date.month - 1]} ${date.day}';
  }
}
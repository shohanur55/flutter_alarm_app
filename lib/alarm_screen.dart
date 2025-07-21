import 'dart:async';
import 'package:flutter/material.dart';
import 'alaram_service.dart';


class AlarmScreen extends StatefulWidget {
  const AlarmScreen({Key? key}) : super(key: key);

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  final AlarmService _alarmService = AlarmService();
  Timer? _uiUpdateTimer;

  @override
  void initState() {
    super.initState();
    _startUIUpdateTimer();
  }

  @override
  void dispose() {
    _uiUpdateTimer?.cancel();
    super.dispose();
  }

  void _startUIUpdateTimer() {
    _uiUpdateTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _formatDateTime(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _getDaysText(List<int> days) {
    if (days.isEmpty) return 'No days selected';

    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final selectedDays = days.map((day) => dayNames[day - 1]).toList();

    if (days.length == 7) return 'Every day';
    if (days.length == 5 && !days.contains(6) && !days.contains(7)) {
      return 'Weekdays';
    }
    if (days.length == 2 && days.contains(6) && days.contains(7)) {
      return 'Weekends';
    }

    return selectedDays.join(', ');
  }

  Duration _getTimeUntilNext(AlarmData alarm) {
    final nextTime = alarm.getNextAlarmTime();
    if (nextTime == null) return Duration.zero;

    final now = DateTime.now();
    final difference = nextTime.difference(now);
    return difference.isNegative ? Duration.zero : difference;
  }

  String _formatDuration(Duration duration) {
    if (duration == Duration.zero) return '';

    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    } else {
      return '${minutes}m';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alarms'),
        backgroundColor: Colors.blue.shade600,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddEditAlarmDialog(),
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.blue.shade50, Colors.white],
          ),
        ),
        child: Column(
          children: [
            // Alarm playing indicator
            if (_alarmService.isAlarmPlaying)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                margin: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.red, width: 2),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.alarm, size: 60, color: Colors.red),
                    const SizedBox(height: 10),
                    const Text(
                      'ALARM RINGING!',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        await _alarmService.stopAlarm();
                        setState(() {});
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 40,
                          vertical: 15,
                        ),
                      ),
                      child: const Text(
                        'STOP ALARM',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Current time
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: StreamBuilder<DateTime>(
                stream: Stream.periodic(
                  const Duration(seconds: 1),
                      (_) => DateTime.now(),
                ),
                builder: (context, snapshot) {
                  final now = snapshot.data ?? DateTime.now();
                  return Text(
                    _formatDateTime(now),
                    style: const TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  );
                },
              ),
            ),

            // Next alarm info
            if (_alarmService.getNextAlarm() != null)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.alarm_on, color: Colors.green.shade600),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Next: ${_alarmService.getNextAlarm()!.title}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade700,
                            ),
                          ),
                          Text(
                            'in ${_formatDuration(_getTimeUntilNext(_alarmService.getNextAlarm()!))}',
                            style: TextStyle(
                              color: Colors.green.shade600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 16),

            // Alarms list
            Expanded(
              child: _alarmService.alarms.isEmpty
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.alarm_off,
                      size: 80,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No alarms set',
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap + to add your first alarm',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              )
                  : ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _alarmService.alarms.length,
                itemBuilder: (context, index) {
                  final alarm = _alarmService.alarms[index];
                  final timeUntilNext = _getTimeUntilNext(alarm);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: Switch(
                        value: alarm.isEnabled,
                        onChanged: (value) async {
                          await _alarmService.toggleAlarm(alarm.id);
                          setState(() {});
                        },
                        activeColor: Colors.blue,
                      ),
                      title: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                _formatTime(alarm.time),
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  color: alarm.isEnabled
                                      ? Colors.black87
                                      : Colors.grey,
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (alarm.isRecurring)
                                Icon(
                                  Icons.repeat,
                                  size: 16,
                                  color: Colors.blue.shade600,
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            alarm.title,
                            style: TextStyle(
                              fontSize: 16,
                              color: alarm.isEnabled
                                  ? Colors.black87
                                  : Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            alarm.isRecurring
                                ? _getDaysText(alarm.selectedDays)
                                : 'One time',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          if (alarm.isEnabled && timeUntilNext.inSeconds > 0)
                            Text(
                              'in ${_formatDuration(timeUntilNext)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.blue.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => _showAddEditAlarmDialog(alarm: alarm),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () => _showDeleteConfirmation(alarm),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddEditAlarmDialog(),
        backgroundColor: Colors.blue.shade600,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  void _showDeleteConfirmation(AlarmData alarm) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Alarm'),
        content: Text('Are you sure you want to delete "${alarm.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await _alarmService.deleteAlarm(alarm.id);
              Navigator.pop(context);
              setState(() {});
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showAddEditAlarmDialog({AlarmData? alarm}) {
    showDialog(
      context: context,
      builder: (context) => AddEditAlarmDialog(
        alarm: alarm,
        onSave: (alarmData) async {
          if (alarm == null) {
            await _alarmService.addAlarm(alarmData);
          } else {
            await _alarmService.updateAlarm(alarmData);
          }
          setState(() {});
        },
      ),
    );
  }
}

class AddEditAlarmDialog extends StatefulWidget {
  final AlarmData? alarm;
  final Function(AlarmData) onSave;

  const AddEditAlarmDialog({
    Key? key,
    this.alarm,
    required this.onSave,
  }) : super(key: key);

  @override
  State<AddEditAlarmDialog> createState() => _AddEditAlarmDialogState();
}

class _AddEditAlarmDialogState extends State<AddEditAlarmDialog> {
  late TextEditingController _titleController;
  late TimeOfDay _selectedTime;
  late bool _isRecurring;
  late List<int> _selectedDays;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.alarm?.title ?? 'Wake up',
    );
    _selectedTime = widget.alarm?.time ?? TimeOfDay.now();
    _isRecurring = widget.alarm?.isRecurring ?? false;
    _selectedDays = List.from(widget.alarm?.selectedDays ?? []);
    _selectedDate = widget.alarm?.oneTimeDate;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.alarm == null ? 'Add Alarm' : 'Edit Alarm'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Alarm Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            ListTile(
              leading: const Icon(Icons.access_time),
              title: Text(_formatTime(_selectedTime)),
              subtitle: const Text('Tap to change time'),
              onTap: _selectTime,
            ),

            const SizedBox(height: 16),

            SwitchListTile(
              title: const Text('Recurring Alarm'),
              subtitle: const Text('Repeat weekly'),
              value: _isRecurring,
              onChanged: (value) {
                setState(() {
                  _isRecurring = value;
                  if (!_isRecurring) {
                    _selectedDays.clear();
                  }
                });
              },
            ),

            if (_isRecurring) ...[
              const SizedBox(height: 16),
              const Text(
                'Select Days:',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              _buildDaySelector(),
            ] else ...[
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.calendar_today),
                title: Text(_selectedDate != null
                    ? _formatDate(_selectedDate!)
                    : 'Today'),
                subtitle: const Text('Tap to change date'),
                onTap: _selectDate,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saveAlarm,
          child: Text(widget.alarm == null ? 'Add' : 'Save'),
        ),
      ],
    );
  }

  Widget _buildDaySelector() {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Wrap(
      spacing: 8,
      children: List.generate(7, (index) {
        final dayNumber = index + 1;
        final isSelected = _selectedDays.contains(dayNumber);

        return FilterChip(
          label: Text(days[index]),
          selected: isSelected,
          onSelected: (selected) {
            setState(() {
              if (selected) {
                _selectedDays.add(dayNumber);
              } else {
                _selectedDays.remove(dayNumber);
              }
            });
          },
          selectedColor: Colors.blue.shade200,
        );
      }),
    );
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final selectedDay = DateTime(date.year, date.month, date.day);

    if (selectedDay == today) return 'Today';
    if (selectedDay == tomorrow) return 'Tomorrow';

    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _selectTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );

    if (picked != null) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  void _saveAlarm() {
    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an alarm title')),
      );
      return;
    }

    if (_isRecurring && _selectedDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one day')),
      );
      return;
    }

    final now = DateTime.now();
    final alarmData = AlarmData(
      id: widget.alarm?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: _titleController.text.trim(),
      time: _selectedTime,
      isEnabled: true,
      isRecurring: _isRecurring,
      selectedDays: _selectedDays,
      oneTimeDate: _isRecurring ? null : (_selectedDate ?? now),
      createdAt: widget.alarm?.createdAt ?? now,
    );

    widget.onSave(alarmData);
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }
}



// import 'dart:async';
// import 'package:flutter/material.dart';
//
// import 'alaram_service.dart';
//
//
// class AlarmScreen extends StatefulWidget {
//   const AlarmScreen({Key? key}) : super(key: key);
//
//   @override
//   State<AlarmScreen> createState() => _AlarmScreenState();
// }
//
// class _AlarmScreenState extends State<AlarmScreen> {
//   final AlarmService _alarmService = AlarmService();
//   DateTime? _selectedTime;
//   DateTime? _savedAlarmTime;
//   bool _isAlarmSet = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _loadSavedAlarm();
//     _checkAlarmStatus();
//   }
//
//   Future<void> _loadSavedAlarm() async {
//     final savedTime = await _alarmService.getSavedAlarmTime();
//     setState(() {
//       _savedAlarmTime = savedTime;
//       _isAlarmSet = savedTime != null && savedTime.isAfter(DateTime.now());
//     });
//   }
//
//   void _checkAlarmStatus() {
//     // Check alarm status every second
//     Timer.periodic(const Duration(seconds: 1), (timer) {
//       if (mounted) {
//         setState(() {
//           // Update UI if alarm is playing
//         });
//       } else {
//         timer.cancel();
//       }
//     });
//   }
//
//   Future<void> _selectTime() async {
//     final TimeOfDay? pickedTime = await showTimePicker(
//       context: context,
//       initialTime: TimeOfDay.now(),
//       builder: (context, child) {
//         return Theme(
//           data: Theme.of(context).copyWith(
//             colorScheme: ColorScheme.fromSeed(
//               seedColor: Colors.blue,
//               brightness: Theme.of(context).brightness,
//             ),
//           ),
//           child: child!,
//         );
//       },
//     );
//
//     if (pickedTime != null) {
//       final now = DateTime.now();
//       DateTime selectedDateTime = DateTime(
//         now.year,
//         now.month,
//         now.day,
//         pickedTime.hour,
//         pickedTime.minute,
//       );
//
//       // If selected time is in the past, set for tomorrow
//       if (selectedDateTime.isBefore(now)) {
//         selectedDateTime = selectedDateTime.add(const Duration(days: 1));
//       }
//
//       setState(() {
//         _selectedTime = selectedDateTime;
//       });
//     }
//   }
//
//   Future<void> _setAlarm() async {
//     if (_selectedTime != null) {
//       try {
//         await _alarmService.setAlarm(_selectedTime!);
//         setState(() {
//           _isAlarmSet = true;
//           _savedAlarmTime = _selectedTime;
//         });
//
//         if (mounted) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(
//               content: Text('Alarm set for ${_formatTime(_selectedTime!)}'),
//               backgroundColor: Colors.green,
//             ),
//           );
//         }
//       } catch (e) {
//         if (mounted) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(
//               content: Text('Failed to set alarm: $e'),
//               backgroundColor: Colors.red,
//             ),
//           );
//         }
//       }
//     }
//   }
//
//   Future<void> _cancelAlarm() async {
//     try {
//       await _alarmService.cancelAlarm();
//       setState(() {
//         _isAlarmSet = false;
//         _savedAlarmTime = null;
//         _selectedTime = null;
//       });
//
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(
//             content: Text('Alarm cancelled'),
//             backgroundColor: Colors.orange,
//           ),
//         );
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text('Failed to cancel alarm: $e'),
//             backgroundColor: Colors.red,
//           ),
//         );
//       }
//     }
//   }
//
//   Future<void> _stopAlarm() async {
//     try {
//       await _alarmService.stopAlarm();
//       setState(() {
//         _isAlarmSet = false;
//       });
//
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(
//             content: Text('Alarm stopped'),
//             backgroundColor: Colors.blue,
//           ),
//         );
//       }
//     } catch (e) {
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text('Failed to stop alarm: $e'),
//             backgroundColor: Colors.red,
//           ),
//         );
//       }
//     }
//   }
//
//   String _formatTime(DateTime dateTime) {
//     final hour = dateTime.hour.toString().padLeft(2, '0');
//     final minute = dateTime.minute.toString().padLeft(2, '0');
//     return '$hour:$minute';
//   }
//
//   String _formatDate(DateTime dateTime) {
//     final now = DateTime.now();
//     final tomorrow = DateTime(now.year, now.month, now.day + 1);
//
//     if (dateTime.day == now.day &&
//         dateTime.month == now.month &&
//         dateTime.year == now.year) {
//       return 'Today';
//     } else if (dateTime.day == tomorrow.day &&
//         dateTime.month == tomorrow.month &&
//         dateTime.year == tomorrow.year) {
//       return 'Tomorrow';
//     } else {
//       return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
//     }
//   }
//
//   Duration _getTimeRemaining() {
//     if (_savedAlarmTime == null) return Duration.zero;
//     final remaining = _savedAlarmTime!.difference(DateTime.now());
//     return remaining.isNegative ? Duration.zero : remaining;
//   }
//
//   String _formatTimeRemaining(Duration duration) {
//     if (duration == Duration.zero) return '';
//
//     final hours = duration.inHours;
//     final minutes = duration.inMinutes.remainder(60);
//     final seconds = duration.inSeconds.remainder(60);
//
//     if (hours > 0) {
//       return '${hours}h ${minutes}m ${seconds}s';
//     } else if (minutes > 0) {
//       return '${minutes}m ${seconds}s';
//     } else {
//       return '${seconds}s';
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final timeRemaining = _getTimeRemaining();
//
//     return Scaffold(
//       appBar: AppBar(
//         title: const Text('Alarm'),
//         backgroundColor: Colors.blue.shade600,
//         foregroundColor: Colors.white,
//       ),
//       body: Container(
//         decoration: BoxDecoration(
//           gradient: LinearGradient(
//             begin: Alignment.topCenter,
//             end: Alignment.bottomCenter,
//             colors: [Colors.blue.shade50, Colors.white],
//           ),
//         ),
//         child: Padding(
//           padding: const EdgeInsets.all(20.0),
//           child: Column(
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               // Alarm status indicator
//               if (_alarmService.isAlarmPlaying)
//                 Container(
//                   padding: const EdgeInsets.all(20),
//                   decoration: BoxDecoration(
//                     color: Colors.red.shade100,
//                     borderRadius: BorderRadius.circular(15),
//                     border: Border.all(color: Colors.red, width: 2),
//                   ),
//                   child: Column(
//                     children: [
//                       Icon(
//                         Icons.alarm,
//                         size: 60,
//                         color: Colors.red,
//                       ),
//                       const SizedBox(height: 10),
//                       Text(
//                         'ALARM RINGING!',
//                         style: TextStyle(
//                           fontSize: 24,
//                           fontWeight: FontWeight.bold,
//                           color: Colors.red,
//                         ),
//                       ),
//                       const SizedBox(height: 20),
//                       ElevatedButton(
//                         onPressed: _stopAlarm,
//                         style: ElevatedButton.styleFrom(
//                           backgroundColor: Colors.red,
//                           foregroundColor: Colors.white,
//                           padding: const EdgeInsets.symmetric(
//                             horizontal: 40,
//                             vertical: 15,
//                           ),
//                         ),
//                         child: const Text(
//                           'STOP ALARM',
//                           style: TextStyle(
//                             fontSize: 18,
//                             fontWeight: FontWeight.bold,
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                 )
//               else ...[
//                 // Current time display
//                 StreamBuilder<DateTime>(
//                   stream: Stream.periodic(
//                     const Duration(seconds: 1),
//                         (_) => DateTime.now(),
//                   ),
//                   builder: (context, snapshot) {
//                     final now = snapshot.data ?? DateTime.now();
//                     return Text(
//                       _formatTime(now),
//                       style: const TextStyle(
//                         fontSize: 48,
//                         fontWeight: FontWeight.bold,
//                         color: Colors.blue,
//                       ),
//                     );
//                   },
//                 ),
//
//                 const SizedBox(height: 40),
//
//                 // Alarm time selector
//                 Card(
//                   elevation: 4,
//                   shape: RoundedRectangleBorder(
//                     borderRadius: BorderRadius.circular(15),
//                   ),
//                   child: Padding(
//                     padding: const EdgeInsets.all(20),
//                     child: Column(
//                       children: [
//                         Text(
//                           'Set Alarm Time',
//                           style: TextStyle(
//                             fontSize: 18,
//                             fontWeight: FontWeight.bold,
//                             color: Colors.grey.shade700,
//                           ),
//                         ),
//                         const SizedBox(height: 20),
//
//                         GestureDetector(
//                           onTap: _selectTime,
//                           child: Container(
//                             padding: const EdgeInsets.symmetric(
//                               horizontal: 30,
//                               vertical: 15,
//                             ),
//                             decoration: BoxDecoration(
//                               border: Border.all(color: Colors.blue),
//                               borderRadius: BorderRadius.circular(10),
//                             ),
//                             child: Text(
//                               _selectedTime != null
//                                   ? _formatTime(_selectedTime!)
//                                   : 'Tap to select time',
//                               style: TextStyle(
//                                 fontSize: 24,
//                                 fontWeight: FontWeight.bold,
//                                 color: _selectedTime != null
//                                     ? Colors.blue
//                                     : Colors.grey.shade600,
//                               ),
//                             ),
//                           ),
//                         ),
//
//                         if (_selectedTime != null) ...[
//                           const SizedBox(height: 10),
//                           Text(
//                             _formatDate(_selectedTime!),
//                             style: TextStyle(
//                               fontSize: 14,
//                               color: Colors.grey.shade600,
//                             ),
//                           ),
//                         ],
//                       ],
//                     ),
//                   ),
//                 ),
//
//                 const SizedBox(height: 30),
//
//                 // Alarm control buttons
//                 if (_isAlarmSet && _savedAlarmTime != null) ...[
//                   Card(
//                     color: Colors.green.shade50,
//                     child: Padding(
//                       padding: const EdgeInsets.all(20),
//                       child: Column(
//                         children: [
//                           Icon(
//                             Icons.alarm_on,
//                             size: 40,
//                             color: Colors.green,
//                           ),
//                           const SizedBox(height: 10),
//                           Text(
//                             'Alarm Set For',
//                             style: TextStyle(
//                               fontSize: 16,
//                               color: Colors.grey.shade700,
//                             ),
//                           ),
//                           Text(
//                             _formatTime(_savedAlarmTime!),
//                             style: const TextStyle(
//                               fontSize: 28,
//                               fontWeight: FontWeight.bold,
//                               color: Colors.green,
//                             ),
//                           ),
//                           Text(
//                             _formatDate(_savedAlarmTime!),
//                             style: TextStyle(
//                               fontSize: 14,
//                               color: Colors.grey.shade600,
//                             ),
//                           ),
//                           if (timeRemaining.inSeconds > 0) ...[
//                             const SizedBox(height: 10),
//                             Text(
//                               'Time remaining: ${_formatTimeRemaining(timeRemaining)}',
//                               style: TextStyle(
//                                 fontSize: 14,
//                                 color: Colors.grey.shade600,
//                               ),
//                             ),
//                           ],
//                         ],
//                       ),
//                     ),
//                   ),
//                   const SizedBox(height: 20),
//                   ElevatedButton(
//                     onPressed: _cancelAlarm,
//                     style: ElevatedButton.styleFrom(
//                       backgroundColor: Colors.orange,
//                       foregroundColor: Colors.white,
//                       padding: const EdgeInsets.symmetric(
//                         horizontal: 40,
//                         vertical: 15,
//                       ),
//                     ),
//                     child: const Text(
//                       'Cancel Alarm',
//                       style: TextStyle(fontSize: 16),
//                     ),
//                   ),
//                 ] else ...[
//                   ElevatedButton(
//                     onPressed: _selectedTime != null ? _setAlarm : null,
//                     style: ElevatedButton.styleFrom(
//                       backgroundColor: Colors.blue,
//                       foregroundColor: Colors.white,
//                       padding: const EdgeInsets.symmetric(
//                         horizontal: 50,
//                         vertical: 15,
//                       ),
//                     ),
//                     child: const Text(
//                       'Set Alarm',
//                       style: TextStyle(fontSize: 18),
//                     ),
//                   ),
//                 ],
//               ],
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
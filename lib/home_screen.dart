import 'package:flutter/material.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'shared_widgets.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

const Color textDark = Color(0xFF1E2A4F);
const Color textMedium = Color(0xFF4B5563);
const Color primaryBlue = Colors.blue;

class HomeScreen extends StatefulWidget {
  final Function(int) onNavigate;
  final Map<String, dynamic> userProfile;
  const HomeScreen({
    super.key,
    required this.onNavigate,
    required this.userProfile,
  });

  @override
  State<HomeScreen> createState() => _HomePageState();
}

class _HomePageState extends State<HomeScreen> {
  final List<MediaContent> _mediaItems = [
    MediaContent(
      url:
          'https://images.unsplash.com/photo-1576091160550-2173dba999ef?q=80&w=2070&auto=format&fit=crop',
    ),
    MediaContent(
      url:
          'https://images.unsplash.com/photo-1593529467220-9d721ceb9a78?q=80&w=1930&auto=format&fit=crop',
    ),
    MediaContent(
      url:
          'https://images.unsplash.com/photo-1505751172876-fa1923c5c528?q=80&w=2070&auto=format&fit=crop',
    ),
    MediaContent(
      url:
          'https://images.unsplash.com/photo-1538108149393-fbbd81895907?q=80&w=2128&auto=format&fit=crop',
    ),
  ];

  final PageController _pageController = PageController();
  Timer? _slideshowTimer;

  List<Map<String, dynamic>> appointments = [];
  List<Map<String, dynamic>> medications = [];

  String aiGreeting = "Analyzing your day...";
  String aiHealthTip = "Drinking enough water can improve energy levels.";
  List<Map<String, dynamic>> prioritizedNotifications = [];

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is Timestamp) return value.toDate();
    return null;
  }

  @override
  void initState() {
    super.initState();
    _setupSlideshow();
    _fetchUserData();
  }

  void _setupSlideshow() {
    _slideshowTimer = Timer.periodic(const Duration(seconds: 9), (timer) {
      if (mounted) {
        int nextPage =
            (_pageController.page?.round() ?? 0 + 1) % _mediaItems.length;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _slideshowTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserData() async {
    final userId = widget.userProfile['id'];

    final appointmentSnapshot = await _firestore
        .collection('appointments')
        .where('userId', isEqualTo: userId)
        .get();

    final medSnapshot = await _firestore
        .collection('medications')
        .where('userId', isEqualTo: userId)
        .get();

    setState(() {
      appointments = appointmentSnapshot.docs.map((doc) {
        final data = doc.data();
        data['type'] = 'appointment';
        data['dueInHours'] = _calculateDueHours(
          data['ateTime'] ?? data['dateTime'],
        );
        return data;
      }).toList();

      medications = medSnapshot.docs.map((doc) {
        final data = doc.data();
        data['type'] = 'medication';
        data['dueInHours'] = _calculateDueHours(data['time']);
        data['status'] = (data['isTaken'] == true) ? 'taken' : 'missed';
        return data;
      }).toList();
    });

    _generateAIBriefing();
    _runAIPrioritization();
  }

  int _calculateDueHours(dynamic time) {
    final date = _parseDate(time);
    if (date == null) return 0;
    return date.difference(DateTime.now()).inHours;
  }

  void _generateAIBriefing() async {
    const apiKey = '<Don\'t Copy Bruhh\!\!, Put your own key na>';

    if (apiKey.isEmpty) {
      setState(() {
        aiHealthTip = "Error: Missing API Key. Cannot fetch health tip.";
      });
      return;
    }

    final model = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: apiKey,
      systemInstruction: Content.text(
        'You are a friendly health assistant. Generate a short, easy-to-follow health tip that is universally applicable. Keep it simple and actionable.',
      ),
    );

    try {
      final response = await model.generateContent([
        Content.text("Provide a single random health tip."),
      ]);

      String tip = "Drink enough water to stay hydrated.";

      if (response.text != null && response.text!.isNotEmpty) {
        tip = response.text!;
      }

      setState(() {
        aiGreeting =
            "You have ${medications.length} medication reminder(s) and ${appointments.length} appointment(s) scheduled.";
        aiHealthTip = tip;
      });
    } catch (e) {
      setState(() {
        aiHealthTip = "Failed to fetch health tip. Please try again.";
      });
    }
  }

  void _runAIPrioritization() {
    List<Map<String, dynamic>> allTasks = [...appointments, ...medications];
    List<Map<String, dynamic>> aiInsights = [];

    final missedMeds = medications
        .where((m) => m['status'] == 'missed')
        .toList();
    if (missedMeds.isNotEmpty) {
      aiInsights.add({
        'title': 'Medicine Predictive Alert',
        'subtitle':
            'We noticed you missed your ${missedMeds[0]['name']}. Consistent medication is key.',
        'type': 'ai_insight',
        'priority': 500,
      });
    }

    final lastCheckup = _parseDate(widget.userProfile['lastCheckup']);
    if (lastCheckup != null &&
        DateTime.now().difference(lastCheckup).inDays > 365) {
      aiInsights.add({
        'title': 'AI Insight: Proactive Care',
        'subtitle':
            "It's been over a year since your last check-up. Schedule one?",
        'type': 'ai_insight',
        'priority': 400,
      });
    }

    for (var task in allTasks) {
      int score = 0;
      if (task['type'] == 'medication') score += 100;
      if (task['type'] == 'appointment') score += 50;

      int hoursUntilDue = task['dueInHours'] ?? 0;
      if (hoursUntilDue <= 0) {
        score += 80;
      } else if (hoursUntilDue <= 6) {
        score += 50;
      } else if (hoursUntilDue <= 24) {
        score += 20;
      }

      task['priority'] = score;
    }

    allTasks.addAll(aiInsights);
    allTasks.sort(
      (a, b) => (b['priority'] as int).compareTo(a['priority'] as int),
    );

    setState(() => prioritizedNotifications = allTasks);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16.0),
          child: SizedBox(height: 200, child: _buildSlideshow()),
        ),
        const SizedBox(height: 24),
        AnimatedListItem(index: 0, child: _buildAIBriefingCard()),
        const SizedBox(height: 20),
        const Padding(
          padding: EdgeInsets.only(left: 8.0),
          child: Text(
            'Prioritized For You:',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: textMedium,
            ),
          ),
        ),
        const SizedBox(height: 10),
        ListView.builder(
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: prioritizedNotifications.length,
          itemBuilder: (context, index) {
            final notification = prioritizedNotifications[index];
            return AnimatedListItem(
              index: index + 1,
              child: _buildNotificationCard(notification),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSlideshow() {
    return PageView.builder(
      controller: _pageController,
      itemCount: _mediaItems.length,
      itemBuilder: (context, index) {
        final item = _mediaItems[index];
        return Image.network(
          item.url,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
        );
      },
    );
  }

  Widget _buildAIBriefingCard() {
    return Card(
      color: Colors.blue.shade50,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.auto_awesome, color: primaryBlue),
                SizedBox(width: 8),
                Text(
                  "AI Daily Briefing",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              aiGreeting,
              style: const TextStyle(fontSize: 16, color: textMedium),
            ),
            const Divider(height: 20),
            Text(
              "Health Tip: $aiHealthTip",
              style: const TextStyle(
                fontSize: 16,
                fontStyle: FontStyle.italic,
                color: textMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard(Map<String, dynamic> notification) {
    IconData icon;
    Color iconColor;
    bool isOverdue = (notification['dueInHours'] ?? 1) < 0;
    bool isAiInsight = notification['type'] == 'ai_insight';

    String title =
        notification['title'] ??
        (notification['type'] == 'medication'
            ? 'Take ${notification['name']}'
            : 'Appt with ${notification['doctorName']}');

    String subtitle = notification['subtitle'] ?? '';
    if (notification['type'] == 'appointment' &&
        notification['ateTime'] != null) {
      final date = parseDate(notification['ateTime']);
      if (date != null)
        subtitle = "${notification['doctorName']} • ${_formatDateTime(date)}";
    } else if (notification['type'] == 'medication' &&
        notification['time'] != null) {
      final date = _parseDate(notification['time']);
      if (date != null) subtitle = "Due: ${_formatDateTime(date)}";
    }

    switch (notification['type']) {
      case 'medication':
        icon = Icons.medication_liquid;
        iconColor = isOverdue ? Colors.red.shade400 : Colors.pink.shade300;
        break;
      case 'appointment':
        icon = Icons.calendar_today;
        iconColor = primaryBlue;
        break;
      case 'ai_insight':
        icon = Icons.lightbulb_outline;
        iconColor = Colors.orange.shade400;
        break;
      default:
        icon = Icons.info_outline;
        iconColor = Colors.grey;
    }

    return GestureDetector(
      onTap: () {
        if (notification['type'] == 'appointment') widget.onNavigate(1);
        if (notification['type'] == 'medication') widget.onNavigate(2);
      },
      child: Card(
        color: isAiInsight ? Colors.orange.shade50 : Colors.white,
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            children: [
              Icon(icon, color: iconColor, size: 30),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: textDark,
                        fontSize: 16,
                      ),
                    ),
                    Text(subtitle, style: const TextStyle(color: textMedium)),
                  ],
                ),
              ),
              if (isOverdue && notification['type'] == 'medication')
                const Text(
                  "OVERDUE",
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                )
              else
                const Icon(Icons.chevron_right, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  DateTime? parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is Timestamp) return value.toDate();
    return null;
  }

  String _formatDateTime(DateTime date) {
    return "${_getMonthName(date.month)} ${date.day}, ${date.year} at ${_formatTimeOfDay(TimeOfDay.fromDateTime(date))}";
  }

  String _formatTimeOfDay(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? "AM" : "PM";
    return "$hour:$minute $period";
  }

  String _getMonthName(int month) {
    const months = [
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "May",
      "Jun",
      "Jul",
      "Aug",
      "Sep",
      "Oct",
      "Nov",
      "Dec",
    ];
    return months[month - 1];
  }
}

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

const Color textMedium = Color(0xFF4B5563);
const Color textDark = Color(0xFF1E2A4F);

class Appointment {
  final String doctorName;
  final String specialty;
  final DateTime dateTime;
  final String patientName;

  Appointment({
    required this.doctorName,
    required this.specialty,
    required this.dateTime,
    required this.patientName,
  });
}

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  DateTime selectedDate = DateTime.now();
  int? selectedDay;

  final List<Appointment> _upcomingAppointments = [];

  @override
  void initState() {
    super.initState();
    _loadUserAppointments();
  }

  Future<void> _loadUserAppointments() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final snapshot = await FirebaseFirestore.instance
        .collection('appointments')
        .where('userId', isEqualTo: user.uid)
        .get();

    final appointments = snapshot.docs.map((doc) {
      final data = doc.data();
      return Appointment(
        doctorName: data['doctorName'],
        specialty: data['specialty'],
        dateTime: (data['dateTime'] as Timestamp).toDate(),
        patientName: data['patientName'],
      );
    }).toList();

    setState(() {
      _upcomingAppointments.addAll(appointments);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildMonthSelector(),
                const SizedBox(height: 16),
                _buildWeekdaysHeader(),
                const SizedBox(height: 8),
                _buildDaysGrid(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Upcoming Appointments',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: textMedium,
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            itemCount: _upcomingAppointments.length,
            itemBuilder: (context, index) {
              final appointment = _upcomingAppointments[index];
              return _buildAppointmentCard(appointment);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMonthSelector() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left_rounded, color: textMedium),
          onPressed: () {
            setState(() {
              selectedDate = DateTime(
                selectedDate.year,
                selectedDate.month - 1,
                1,
              );
              selectedDay = null;
            });
          },
        ),
        Text(
          "${_getMonthName(selectedDate.month)} ${selectedDate.year}",
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: textDark,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right_rounded, color: textMedium),
          onPressed: () {
            setState(() {
              selectedDate = DateTime(
                selectedDate.year,
                selectedDate.month + 1,
                1,
              );
              selectedDay = null;
            });
          },
        ),
      ],
    );
  }

  Widget _buildWeekdaysHeader() {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        Text('Mo'),
        Text('Tu'),
        Text('We'),
        Text('Th'),
        Text('Fr'),
        Text('Sa'),
        Text('Su'),
      ],
    );
  }

  Widget _buildDaysGrid() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 7,
      children: List.generate(30, (index) {
        int day = index + 1;
        bool isSelected = day == selectedDay;
        return GestureDetector(
          onTap: () {
            setState(() {
              selectedDay = day;
            });
            _showBookingForm(context, day);
          },
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected ? Colors.blue : Colors.transparent,
            ),
            alignment: Alignment.center,
            child: Text(
              '$day',
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.black,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildAppointmentCard(Appointment appointment) {
    final formattedDate = DateFormat(
      'dd MMM yyyy, hh:mm a',
    ).format(appointment.dateTime);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        title: Text(
          appointment.doctorName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('${appointment.specialty}\n$formattedDate'),
        trailing: const Icon(Icons.chevron_right, color: textMedium),
      ),
    );
  }

  int _calculateAge(DateTime dob) {
    final today = DateTime.now();
    int age = today.year - dob.year;
    if (today.month < dob.month ||
        (today.month == dob.month && today.day < dob.day)) {
      age--;
    }
    return age;
  }

  void _showBookingForm(BuildContext context, int day) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    if (!mounted) return;

    final userData = userDoc.data();
    final String userName = userData?['name'] ?? '';

    DateTime? dob;
    if (userData != null && userData['dob'] != null) {
      final dobValue = userData['dob'];
      if (dobValue is Timestamp) {
        dob = dobValue.toDate();
      } else if (dobValue is String) {
        try {
          dob = DateTime.parse(dobValue);
        } catch (_) {
          try {
            dob = DateFormat('MMM d, yyyy').parse(dobValue);
          } catch (_) {
            dob = null;
          }
        }
      }
    }

    final String userAge = dob != null ? _calculateAge(dob).toString() : '';

    final TextEditingController nameController = TextEditingController(
      text: userName,
    );
    final TextEditingController ageController = TextEditingController(
      text: userAge,
    );
    final TextEditingController reasonController = TextEditingController();
    String? selectedHospital;
    String? selectedDoctor;
    TimeOfDay? selectedTime;

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            top: 16,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: StatefulBuilder(
                builder: (context, setModalState) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Center(
                        child: Text(
                          "Book Appointment",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          "for $day ${_getMonthName(selectedDate.month)} ${selectedDate.year}",
                          style: const TextStyle(
                            fontSize: 16,
                            color: textMedium,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: nameController,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: "Full Name",
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: ageController,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: "Age",
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: reasonController,
                        decoration: const InputDecoration(
                          labelText: "Reason for Visit",
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        decoration: const InputDecoration(
                          labelText: "Select Hospital",
                          border: OutlineInputBorder(),
                        ),
                        value: selectedHospital,
                        items:
                            [
                                  "City Hospital",
                                  "Green Valley Clinic",
                                  "Metro Health",
                                ]
                                .map(
                                  (hospital) => DropdownMenuItem(
                                    value: hospital,
                                    child: Text(hospital),
                                  ),
                                )
                                .toList(),
                        onChanged: (value) =>
                            setModalState(() => selectedHospital = value),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        decoration: const InputDecoration(
                          labelText: "Select Doctor",
                          border: OutlineInputBorder(),
                        ),
                        value: selectedDoctor,
                        items:
                            [
                                  "Dr. Emily Carter",
                                  "Dr. John Smith",
                                  "Dr. Sophia Lee",
                                ]
                                .map(
                                  (doctor) => DropdownMenuItem(
                                    value: doctor,
                                    child: Text(doctor),
                                  ),
                                )
                                .toList(),
                        onChanged: (value) =>
                            setModalState(() => selectedDoctor = value),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              selectedTime != null
                                  ? "Time: ${selectedTime!.format(context)}"
                                  : "Select Time",
                              style: const TextStyle(fontSize: 16),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () async {
                              final time = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.now(),
                              );
                              if (time != null) {
                                setModalState(() {
                                  selectedTime = time;
                                });
                              }
                            },
                            child: const Text("Pick Time"),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () async {
                            if (reasonController.text.isEmpty ||
                                selectedHospital == null ||
                                selectedDoctor == null ||
                                selectedTime == null) {
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Please fill all fields."),
                                ),
                              );
                              return;
                            }

                            final appointmentDateTime = DateTime(
                              selectedDate.year,
                              selectedDate.month,
                              day,
                              selectedTime!.hour,
                              selectedTime!.minute,
                            );

                            final newAppointment = Appointment(
                              doctorName: selectedDoctor!,
                              specialty: 'General Physician',
                              dateTime: appointmentDateTime,
                              patientName: userName,
                            );

                            if (!mounted) return;
                            setState(
                              () => _upcomingAppointments.add(newAppointment),
                            );

                            await FirebaseFirestore.instance
                                .collection('appointments')
                                .add({
                                  'userId': user.uid,
                                  'doctorName': selectedDoctor,
                                  'specialty': 'General Physician',
                                  'dateTime': Timestamp.fromDate(
                                    appointmentDateTime,
                                  ),
                                  'patientName': userName,
                                  'hospital': selectedHospital,
                                  'reason': reasonController.text,
                                });

                            if (!mounted) return;
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  "Appointment booked with $selectedDoctor at ${selectedTime!.format(context)}!",
                                ),
                              ),
                            );
                          },
                          child: const Text('Book Appointment'),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  String _getMonthName(int month) {
    List<String> months = [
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

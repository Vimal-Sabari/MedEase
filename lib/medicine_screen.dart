import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

const Color textDark = Color(0xFF1E2A4F);
const Color textMedium = Color(0xFF4B5563);

class Medication {
  final String id;
  final String name;
  final String dosage;
  final TimeOfDay time;
  bool isTaken;

  Medication({
    required this.id,
    required this.name,
    required this.dosage,
    required this.time,
    this.isTaken = false,
  });

  factory Medication.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final Timestamp ts = data['time'];
    final dateTime = ts.toDate();
    return Medication(
      id: doc.id,
      name: data['name'] ?? '',
      dosage: data['dosage'] ?? '',
      time: TimeOfDay(hour: dateTime.hour, minute: dateTime.minute),
      isTaken: data['isTaken'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'dosage': dosage,
      'time': Timestamp.fromDate(
        DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
          time.hour,
          time.minute,
        ),
      ),
      'isTaken': isTaken,
    };
  }
}

class MedicineScreen extends StatefulWidget {
  const MedicineScreen({super.key});

  @override
  State<MedicineScreen> createState() => _MedicineScreenState();
}

class _MedicineScreenState extends State<MedicineScreen> {
  final CollectionReference _medRef = FirebaseFirestore.instance.collection(
    'medications',
  );
  List<Medication> _medications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchMedications();
  }

  Future<void> _fetchMedications() async {
    final snapshot = await _medRef.get();
    final meds = snapshot.docs.map((doc) => Medication.fromDoc(doc)).toList();
    setState(() {
      _medications = meds;
      _isLoading = false;
    });
  }

  Future<void> _markAsTaken(Medication med) async {
    await _medRef.doc(med.id).update({'isTaken': true});
    setState(() => med.isTaken = true);
  }

  Future<void> _addMedication() async {
    final nameController = TextEditingController();
    final dosageController = TextEditingController();
    TimeOfDay? selectedTime;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text("Add New Medication"),
          content: StatefulBuilder(
            builder: (context, setStateDialog) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: "Medication Name",
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: dosageController,
                      decoration: const InputDecoration(
                        labelText: "Dosage (e.g., 10mg, 1 tablet)",
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          selectedTime?.format(context) ?? "No Time Set",
                          style: const TextStyle(color: textMedium),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: () async {
                            final time = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay.now(),
                            );
                            if (time != null)
                              setStateDialog(() => selectedTime = time);
                          },
                          child: const Text("Set Time"),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.isNotEmpty &&
                    dosageController.text.isNotEmpty &&
                    selectedTime != null) {
                  final newMed = Medication(
                    id: '',
                    name: nameController.text,
                    dosage: dosageController.text,
                    time: selectedTime!,
                  );
                  final docRef = await _medRef.add(newMed.toMap());
                  setState(() {
                    _medications.add(
                      Medication(
                        id: docRef.id,
                        name: newMed.name,
                        dosage: newMed.dosage,
                        time: newMed.time,
                      ),
                    );
                  });
                  Navigator.pop(context);
                }
              },
              child: const Text("Add"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());

    final now = TimeOfDay.now();
    final nowMinutes = now.hour * 60 + now.minute;

    final actionableMeds = _medications.where((m) {
      final medMinutes = m.time.hour * 60 + m.time.minute;
      return !m.isTaken && medMinutes >= nowMinutes;
    }).toList();

    final completed = _medications.where((m) => m.isTaken).toList();

    final missed = _medications.where((m) {
      final medMinutes = m.time.hour * 60 + m.time.minute;
      return !m.isTaken && medMinutes < nowMinutes;
    }).toList();

    actionableMeds.sort(
      (a, b) => (a.time.hour * 60 + a.time.minute).compareTo(
        b.time.hour * 60 + b.time.minute,
      ),
    );
    completed.sort(
      (a, b) => (a.time.hour * 60 + a.time.minute).compareTo(
        b.time.hour * 60 + b.time.minute,
      ),
    );
    missed.sort(
      (a, b) => (a.time.hour * 60 + a.time.minute).compareTo(
        b.time.hour * 60 + b.time.minute,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Today\'s Schedule',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: textMedium,
              ),
            ),
            ElevatedButton.icon(
              onPressed: _addMedication,
              icon: const Icon(Icons.add, size: 18),
              label: const Text("Add New"),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(8.0),
            children: [
              if (missed.isNotEmpty)
                ..._buildMedicationSection(
                  "Missed",
                  missed,
                  Colors.red,
                  allowTake: false,
                ),
              if (actionableMeds.isNotEmpty)
                ..._buildMedicationSection(
                  "Upcoming",
                  actionableMeds,
                  Colors.blue,
                  allowTake: true,
                ),
              if (completed.isNotEmpty)
                ..._buildMedicationSection(
                  "Completed",
                  completed,
                  Colors.green,
                  allowTake: false,
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _buildMedicationSection(
    String title,
    List<Medication> meds,
    Color color, {
    required bool allowTake,
  }) {
    return [
      Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ),
      const SizedBox(height: 8),
      ...meds
          .map((med) => _buildMedicationCard(med, color, allowTake))
          .toList(),
      const SizedBox(height: 24),
    ];
  }

  Widget _buildMedicationCard(
    Medication med,
    Color statusColor,
    bool allowTake,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Icon(
              Icons.medication_liquid_outlined,
              color: statusColor,
              size: 30,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    med.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: textDark,
                    ),
                  ),
                  Text(
                    med.dosage,
                    style: const TextStyle(fontSize: 14, color: textMedium),
                  ),
                  Text(
                    "Due: ${med.time.format(context)}",
                    style: const TextStyle(fontSize: 14, color: textMedium),
                  ),
                ],
              ),
            ),
            if (!med.isTaken && allowTake)
              TextButton(
                onPressed: () => _markAsTaken(med),
                child: const Text("Take"),
              )
            else if (med.isTaken)
              const Icon(Icons.check_circle, color: Colors.green, size: 30),
          ],
        ),
      ),
    );
  }
}

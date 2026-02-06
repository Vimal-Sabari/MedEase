import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

const Color textMedium = Color(0xFF4B5563);

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Map<String, dynamic>> history = [];
  List<Map<String, dynamic>> filteredHistory = [];
  String searchQuery = "";
  bool sortNewestFirst = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final snapshot = await FirebaseFirestore.instance
        .collection('history')
        .where('userId', isEqualTo: user.uid)
        .get();

    final loadedHistory = snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        'title': data['title'],
        'content': data['content'],
        'date': (data['date'] as Timestamp).toDate(),
      };
    }).toList();

    setState(() {
      history = loadedHistory;
      _applySearchAndSort("");
    });
  }

  void _applySearchAndSort(String query) {
    setState(() {
      searchQuery = query.toLowerCase();
      List<Map<String, dynamic>> tempHistory = history.where((record) {
        final titleMatch = record['title'].toLowerCase().contains(searchQuery);
        final contentMatch = record['content'].toLowerCase().contains(
          searchQuery,
        );
        return titleMatch || contentMatch;
      }).toList();

      tempHistory.sort((a, b) {
        return (b['date'] as DateTime).compareTo(a['date'] as DateTime);
      });

      filteredHistory = sortNewestFirst
          ? tempHistory
          : tempHistory.reversed.toList();
    });
  }

  Future<void> _addHistory() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    String title = "";
    String content = "";
    DateTime? pickedDate;

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text("Add Medical History"),
          content: StatefulBuilder(
            builder: (context, setStateDialog) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      decoration: const InputDecoration(labelText: "Title"),
                      onChanged: (val) => title = val,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      decoration: const InputDecoration(labelText: "Details"),
                      maxLines: 3,
                      onChanged: (val) => content = val,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          pickedDate == null
                              ? "No Date Chosen"
                              : "${pickedDate!.day}/${pickedDate!.month}/${pickedDate!.year}",
                          style: const TextStyle(color: textMedium),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: () async {
                            final date = await showDatePicker(
                              context: context,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                              initialDate: DateTime.now(),
                            );
                            if (date != null)
                              setStateDialog(() => pickedDate = date);
                          },
                          child: const Text("Pick Date"),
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
                if (title.isNotEmpty &&
                    content.isNotEmpty &&
                    pickedDate != null) {
                  final docRef = await FirebaseFirestore.instance
                      .collection('history')
                      .add({
                        'userId': user.uid,
                        'title': title,
                        'content': content,
                        'date': pickedDate,
                      });

                  setState(() {
                    history.add({
                      'id': docRef.id,
                      'title': title,
                      'content': content,
                      'date': pickedDate,
                    });
                    _applySearchAndSort(searchQuery);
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

  Future<void> _editHistory(Map<String, dynamic> record) async {
    String title = record['title'];
    String content = record['content'];
    DateTime? pickedDate = record['date'];

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text("Edit Medical History"),
          content: StatefulBuilder(
            builder: (context, setStateDialog) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: TextEditingController(text: title),
                      decoration: const InputDecoration(labelText: "Title"),
                      onChanged: (val) => title = val,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: TextEditingController(text: content),
                      decoration: const InputDecoration(labelText: "Details"),
                      maxLines: 3,
                      onChanged: (val) => content = val,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          pickedDate == null
                              ? "No Date Chosen"
                              : "${pickedDate!.day}/${pickedDate!.month}/${pickedDate!.year}",
                          style: const TextStyle(color: textMedium),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: () async {
                            final date = await showDatePicker(
                              context: context,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                              initialDate: pickedDate ?? DateTime.now(),
                            );
                            if (date != null)
                              setStateDialog(() => pickedDate = date);
                          },
                          child: const Text("Change"),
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
                if (title.isNotEmpty &&
                    content.isNotEmpty &&
                    pickedDate != null) {
                  await FirebaseFirestore.instance
                      .collection('history')
                      .doc(record['id'])
                      .update({
                        'title': title,
                        'content': content,
                        'date': pickedDate,
                      });

                  setState(() {
                    final index = history.indexWhere(
                      (r) => r['id'] == record['id'],
                    );
                    if (index != -1)
                      history[index] = {
                        'id': record['id'],
                        'title': title,
                        'content': content,
                        'date': pickedDate,
                      };
                    _applySearchAndSort(searchQuery);
                  });

                  Navigator.pop(context);
                }
              },
              child: const Text("Save"),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteHistory(Map<String, dynamic> record) async {
    await FirebaseFirestore.instance
        .collection('history')
        .doc(record['id'])
        .delete();
    setState(() {
      history.removeWhere((r) => r['id'] == record['id']);
      _applySearchAndSort(searchQuery);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          decoration: InputDecoration(
            hintText: 'Search records...',
            prefixIcon: const Icon(Icons.search, color: textMedium),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(30),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 12,
            ),
          ),
          onChanged: (value) => _applySearchAndSort(value),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: () {
                setState(() {
                  sortNewestFirst = !sortNewestFirst;
                  filteredHistory = filteredHistory.reversed.toList();
                });
              },
              icon: const Icon(Icons.sort, color: textMedium),
              label: Text(sortNewestFirst ? "Newest First" : "Oldest First"),
            ),
            ElevatedButton(
              onPressed: _addHistory,
              child: const Text("Add Record"),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: filteredHistory.isEmpty
              ? const Center(
                  child: Text(
                    "No records found",
                    style: TextStyle(color: textMedium),
                  ),
                )
              : ListView.builder(
                  itemCount: filteredHistory.length,
                  itemBuilder: (context, index) {
                    final record = filteredHistory[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ExpansionTile(
                        title: Text(
                          record['title'],
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          "${record['date'].day}/${record['date'].month}/${record['date'].year}",
                          style: const TextStyle(color: textMedium),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                record['content'],
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: textMedium,
                                ),
                              ),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () => _editHistory(record),
                                icon: const Icon(Icons.edit, size: 18),
                                label: const Text("Edit"),
                              ),
                              TextButton.icon(
                                onPressed: () => _deleteHistory(record),
                                icon: const Icon(
                                  Icons.delete,
                                  size: 18,
                                  color: Colors.red,
                                ),
                                label: const Text(
                                  "Delete",
                                  style: TextStyle(color: Colors.red),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

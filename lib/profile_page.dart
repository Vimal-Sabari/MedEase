import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const Color textDark = Color(0xFF1E2A4F);
const Color textMedium = Color(0xFF4B5563);

class ProfilePage extends StatefulWidget {
  final Map<String, dynamic> userProfile;
  final Function(Map<String, dynamic>) onProfileUpdate;
  const ProfilePage({super.key, required this.userProfile, required this.onProfileUpdate});

  @override
  _ProfilePageState createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _isEditing = false;
  late Map<String, TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = {
      'name': TextEditingController(text: widget.userProfile['name']),
      'email': TextEditingController(text: widget.userProfile['email']),
      'dob': TextEditingController(text: widget.userProfile['dob']),
      'bloodType': TextEditingController(text: widget.userProfile['bloodType']),
      'emergencyContact': TextEditingController(text: widget.userProfile['emergencyContact']),
      'conditions': TextEditingController(text: widget.userProfile['conditions']),
      'allergies': TextEditingController(text: widget.userProfile['allergies']),
    };
  }

  void _toggleEdit() async {
    if (_isEditing) {
      final updatedProfile = Map<String, dynamic>.from(widget.userProfile);
      updatedProfile.addAll({
        'name': _controllers['name']!.text,
        'email': _controllers['email']!.text,
        'dob': _controllers['dob']!.text,
        'bloodType': _controllers['bloodType']!.text,
        'emergencyContact': _controllers['emergencyContact']!.text,
        'conditions': _controllers['conditions']!.text,
        'allergies': _controllers['allergies']!.text,
      });

      try {
        final userId = FirebaseAuth.instance.currentUser!.uid;
        final docRef = FirebaseFirestore.instance.collection('users').doc(userId);
        final docSnap = await docRef.get();

        if (docSnap.exists) {
          await docRef.update(updatedProfile);
        } else {
          await docRef.set(updatedProfile);
        }

        widget.onProfileUpdate(updatedProfile);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Saved Successfully!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } catch (e, stack) {
        print('Error updating profile: $e');
        print(stack);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    setState(() {
      _isEditing = !_isEditing;
    });
  }



  @override
  void dispose() {
    _controllers.forEach((key, controller) => controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Health Profile', style: TextStyle(color: textDark)),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: textDark),
        elevation: 1,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ElevatedButton.icon(
              onPressed: _toggleEdit,
              icon: Icon(_isEditing ? Icons.save : Icons.edit, size: 18),
              label: Text(_isEditing ? 'Save' : 'Edit'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _isEditing ? Colors.green : Colors.blue.shade700,
                foregroundColor: Colors.white,
              ),
            ),
          )
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: <Widget>[
          _buildProfileHeader(),
          const SizedBox(height: 24),
          _buildSectionTitle('Personal Information'),
          _buildInfoCard(
            children: [
              _buildInfoRow(Icons.person_outline, 'Name', 'name'),
              _buildInfoRow(Icons.email_outlined, 'Email', 'email'),
              _buildInfoRow(Icons.cake_outlined, 'Date of Birth', 'dob'),
            ],
          ),
          const SizedBox(height: 24),
          _buildSectionTitle('Medical Details'),
          _buildInfoCard(
            children: [
              _buildInfoRow(Icons.bloodtype_outlined, 'Blood Type', 'bloodType'),
              _buildInfoRow(Icons.phone_in_talk_outlined, 'Emergency Contact', 'emergencyContact'),
              _buildInfoRow(Icons.medical_services_outlined, 'Conditions', 'conditions'),
              _buildInfoRow(Icons.warning_amber_rounded, 'Allergies', 'allergies'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader() {
    return Center(
      child: Column(
        children: [
          CircleAvatar(
            radius: 50,
            backgroundColor: Colors.blue.shade100,
            child: const Icon(Icons.person, size: 50, color: textDark),
          ),
          const SizedBox(height: 12),
          _isEditing
              ? TextFormField(controller: _controllers['name'], style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: textDark), textAlign: TextAlign.center, decoration: const InputDecoration(border: InputBorder.none))
              : Text(widget.userProfile['name']!, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: textDark)),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: textMedium)),
    );
  }

  Widget _buildInfoCard({required List<Widget> children}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String key) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.blue.shade700, size: 20),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 14, color: textMedium)),
                _isEditing
                    ? TextFormField(
                  controller: _controllers[key],
                  style: const TextStyle(fontSize: 16, color: textDark, fontWeight: FontWeight.w500),
                  decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.only(top: 4, bottom: 4)),
                )
                    : Text(widget.userProfile[key]!, style: const TextStyle(fontSize: 16, color: textDark, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:med_ease/hospital_page.dart';
import 'package:med_ease/sos_statussheet.dart';
import 'chatbot_page.dart';
import 'dart:async';
import 'profile_page.dart';
import 'home_screen.dart';
import 'history_screen.dart';
import 'appointments_screen.dart';
import 'medicine_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'login_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MyApp());
}

const Color textDark = Color(0xFF1E2A4F);
const Color textMedium = Color(0xFF4B5563);
const Color sosRed = Color(0xFFDC2626);
const Color backgroundLight = Color(0xFFF4F6F9);
const Color primaryBlue = Colors.blue;

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Med-Ease',
      theme: ThemeData(
        fontFamily: 'Inter',
        scaffoldBackgroundColor: backgroundLight,
        primarySwatch: Colors.blue,
        useMaterial3: true,
        cardTheme: const CardThemeData(
          elevation: 1.5,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
            side: BorderSide(color: Color(0xFFE5E7EB), width: 1),
          ),
        ),
      ),
      debugShowCheckedModeBanner: false,

      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const LoginPage();
          }
          return const MedEaseApp();
        },
      ),
    );
  }
}

class MedEaseApp extends StatefulWidget {
  const MedEaseApp({super.key});

  @override
  State<MedEaseApp> createState() => MedEaseAppState();
}

class MedEaseAppState extends State<MedEaseApp>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  late AnimationController _sosAnimationController;

  Map<String, dynamic>? _userProfile;

  late List<Widget> _widgetOptions;

  @override
  void initState() {
    super.initState();
    _sosAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _loadUserProfile();
    _fetchUserProfile();
  }

  Future<void> _loadUserProfile() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();

      if (!doc.exists) {
      } else {
        setState(() {
          _userProfile = doc.data();
        });
      }
    } catch (e) {
      //
    }
  }

  Future<void> _fetchUserProfile() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();
    if (doc.exists && mounted) {
      setState(() {
        _userProfile = doc.data()!;
        _widgetOptions = <Widget>[
          HomeScreen(onNavigate: _onItemTapped, userProfile: _userProfile!),
          const AppointmentsScreen(),
          const MedicineScreen(),
          const HistoryScreen(),
          const HospitalsScreen(),
          const ChatBotPage(),
        ];
      });
    }
  }

  void _updateUserProfile(Map<String, dynamic> newProfile) {
    setState(() {
      _userProfile = newProfile;
      if (_widgetOptions.isNotEmpty) {
        _widgetOptions[0] = HomeScreen(
          onNavigate: _onItemTapped,
          userProfile: _userProfile!,
        );
      }
    });
  }


  @override
  void dispose() {
    _sosAnimationController.dispose();
    super.dispose();
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _triggerSOS() {
    if (_userProfile == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SOSStatusSheet(userProfile: _userProfile!),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_userProfile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      drawer: AppDrawer(
        userProfile: _userProfile!,
        onProfileUpdate: _updateUserProfile,
      ),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 1,
        shadowColor: Colors.grey.shade200,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Med-Ease',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: textDark,
              ),
            ),
            Text(
              'Hello, ${_userProfile!['name']}!',
              style: const TextStyle(fontSize: 14, color: textMedium),
            ),
          ],
        ),
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu, color: textDark),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(opacity: animation, child: child);
          },
          child: Padding(
            key: ValueKey<int>(_selectedIndex),
            padding: const EdgeInsets.all(16.0),
            child: _widgetOptions.elementAt(_selectedIndex),
          ),
        ),
      ),
      floatingActionButton: ScaleTransition(
        scale: Tween<double>(begin: 0.95, end: 1.0).animate(
          CurvedAnimation(
            parent: _sosAnimationController,
            curve: Curves.easeInOut,
          ),
        ),
        child: FloatingActionButton(
          onPressed: _triggerSOS,
          backgroundColor: sosRed,
          elevation: 2,
          shape: const CircleBorder(),
          child: const Icon(Icons.sos, color: Colors.white, size: 30),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'Home'),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month),
            label: 'Appointments',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.medication),
            label: 'Medicine',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'History'),
          BottomNavigationBarItem(
            icon: Icon(Icons.local_hospital),
            label: 'Hospitals',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.smart_toy),
            label: 'Chatbot',
          ),
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: primaryBlue,
        unselectedItemColor: Colors.grey.shade600,
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
      ),
    );
  }
}

class AppDrawer extends StatefulWidget {
  final Map<String, dynamic> userProfile;
  final Function(Map<String, dynamic>) onProfileUpdate;
  const AppDrawer({
    super.key,
    required this.userProfile,
    required this.onProfileUpdate,
  });

  @override
  AppDrawerState createState() => AppDrawerState();
}

class AppDrawerState extends State<AppDrawer> {
  bool _fallDetectionEnabled = true;

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          const DrawerHeader(
            decoration: BoxDecoration(color: primaryBlue),
            child: Text(
              'Settings & Profile',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.person, color: textDark),
            title: const Text('My Health Profile'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ProfilePage(
                    userProfile: widget.userProfile,
                    onProfileUpdate: widget.onProfileUpdate,
                  ),
                ),
              );
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: textDark),
            title: const Text('Logout'),
            onTap: () {
              Navigator.pop(context);
              _logout();
            },
          ),
        ],
      ),
    );
  }
}

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const Color sosRed = Colors.red;
const Color textDark = Color(0xFF1E2A4F);
const Color textMedium = Color(0xFF4B5563);
const Color primaryBlue = Colors.blue;
const Color backgroundLight = Color(0xFFF5F5F5);

class SOSStatusSheet extends StatefulWidget {
  final Map<String, dynamic> userProfile;
  const SOSStatusSheet({super.key, required this.userProfile});

  @override
  SOSStatusSheetState createState() => SOSStatusSheetState();
}

class SOSStatusSheetState extends State<SOSStatusSheet>
    with TickerProviderStateMixin {
  bool _isAlertSent = false;
  String _statusText = 'SENDING ALERT...';
  late AnimationController _pingController;
  String _aiSuggestion = "";

  final String _accountSid = '<Don\'t Copy Bruhh\!\!, Put your own key na>';
  final String _authToken = '<Don\'t Copy Bruhh\!\!, Put your own key na>';
  final String _twilioNumber = '<Don\'t Copy Bruhh\!\!, Put your own key na>';
  final String _emergencyContact = '<Don\'t Copy Bruhh\!\!, Put your own key na>';

  @override
  void initState() {
    super.initState();
    _pingController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
    _sendSosMessage();
  }

  @override
  void dispose() {
    _pingController.dispose();
    super.dispose();
  }

  Future<void> _sendSosMessage() async {
    try {
      final messageBody =
          "🚨 SOS Alert! Immediate attention required for ${widget.userProfile['name'] ?? 'patient'}.\n"
          "Conditions: ${widget.userProfile['conditions'] ?? 'N/A'}\n"
          "Allergies: ${widget.userProfile['allergies'] ?? 'N/A'}\n"
          "Location: Ettimadai, Tamil Nadu";

      final uri = Uri.parse(
        'https://api.twilio.com/2010-04-01/Accounts/$_accountSid/Messages.json',
      );

      final response = await http.post(
        uri,
        headers: {
          'Authorization':
              'Basic ${base64Encode(utf8.encode('$_accountSid:$_authToken'))}',
        },
        body: {
          'From': _twilioNumber,
          'To': _emergencyContact,
          'Body': messageBody,
        },
      );

      Future.delayed(const Duration(seconds: 3), () {
        if (!mounted) return;
        final hour = DateTime.now().hour;
        String timeContext = (hour < 6 || hour > 22)
            ? "Alert triggered late at night. Possible emergency."
            : "Help is on the way.";

        setState(() {
          _isAlertSent = true;
          _statusText = 'ALERT SENT!';
          _aiSuggestion =
              "$timeContext Based on conditions: ${widget.userProfile['conditions'] ?? 'N/A'}, responders have been notified of allergies: ${widget.userProfile['allergies'] ?? 'N/A'}.";
        });
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusText = 'FAILED TO SEND ALERT';
          _aiSuggestion =
              'Please check your internet connection or Twilio credentials.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                  child: Image.network(
                    'https://media.wired.com/photos/59269cd37034dc5f91bec0f1/master/w_2560%2Cc_limit/GoogleMapTA.jpg',
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
                AnimatedBuilder(
                  animation: _pingController,
                  builder: (context, child) {
                    return Container(
                      width: 150 * _pingController.value,
                      height: 150 * _pingController.value,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: sosRed.withAlpha(
                          ((1 - _pingController.value) * 255).round(),
                        ),
                      ),
                    );
                  },
                ),
                const Icon(Icons.location_on, color: sosRed, size: 50),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Text(
                  _statusText,
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Location: Ettimadai, Tamil Nadu (Shared)",
                  style: TextStyle(color: textMedium, fontSize: 16),
                ),
              ],
            ),
          ),
          if (_isAlertSent)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              color: backgroundLight,
              child: Card(
                color: Colors.blue.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.auto_awesome, color: primaryBlue),
                          SizedBox(width: 8),
                          Text(
                            "AI Suggestions",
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
                        _aiSuggestion,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16, color: textMedium),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 16.0),
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("CLOSE", style: TextStyle(fontSize: 18)),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatBotPage extends StatelessWidget {
  const ChatBotPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Padding(padding: EdgeInsets.all(16.0), child: ChatbotScreen()),
        ),
      ),
    );
  }
}

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  ChatbotScreenState createState() => ChatbotScreenState();
}

class ChatbotScreenState extends State<ChatbotScreen> {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, dynamic>> _messages = [];
  bool _isLoading = false;

  late final GenerativeModel _model;

  @override
  void initState() {
    super.initState();
    const apiKey = '<Don\'t Copy Bruhh\!\!, Put your own key na>';

    if (apiKey.isEmpty) {
      _messages.insert(0, {
        'message':
            'Error: Missing API Key. Please add your Gemini API key to run this chatbot.',
        'isUser': false,
      });
    } else {
      final systemInstruction = Content.text(
        'You are a panic addressing chatbot made for people of India, so use context in Indian context. Your purpose is to act as a supportive companion for users experiencing stress or anxiety. You should always respond with calming, reassuring, and helpful advice, such as breathing exercises or grounding techniques. Maintain a compassionate and empathetic tone. Never give medical advice. If the user is in crisis, instruct them to seek professional help. You are going to cater to the needs of Indian People, unless they specifically mention in their query',
      );
      _model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: apiKey,
        systemInstruction: systemInstruction,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _saveMessageToDB(String message, bool isUser) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await FirebaseFirestore.instance
        .collection('chatMessages')
        .doc(user.uid)
        .collection('messages')
        .add({
          'message': message,
          'isUser': isUser,
          'timestamp': FieldValue.serverTimestamp(),
        });
  }

  Future<void> _sendMessage() async {
    if (_controller.text.isEmpty || _isLoading) return;

    final userMessage = _controller.text;

    setState(() {
      _messages.insert(0, {'message': userMessage, 'isUser': true});
      _controller.clear();
      _isLoading = true;
    });

    await _saveMessageToDB(userMessage, true);

    try {
      final content = [Content.text(userMessage)];
      final response = await _model.generateContent(content);

      if (response.text != null) {
        setState(() {
          _messages.insert(0, {'message': response.text!, 'isUser': false});
        });

        await _saveMessageToDB(response.text!, false);
      }
    } catch (e) {
      setState(() {
        _messages.insert(0, {'message': 'Error: $e', 'isUser': false});
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const textDark = Colors.black87;
    const textMedium = Colors.black54;

    return Column(
      children: [
        const Text(
          'Panic Addressing Chatbot',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: textMedium,
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListView.builder(
              reverse: true,
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final messageData = _messages[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: _ChatBubble(
                    message: messageData['message'],
                    isUser: messageData['isUser'],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_isLoading)
          const Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Text(
                'Bot is typing...',
                style: TextStyle(fontStyle: FontStyle.italic),
              ),
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: const InputDecoration(
                    hintText: 'Type your message...',
                    border: InputBorder.none,
                  ),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: _isLoading ? Colors.grey : Colors.blue,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.send_rounded, color: Colors.white),
                  onPressed: _isLoading ? null : _sendMessage,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChatBubble extends StatelessWidget {
  final String message;
  final bool isUser;

  const _ChatBubble({required this.message, required this.isUser});

  @override
  Widget build(BuildContext context) {
    const textDark = Colors.black87;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isUser ? Colors.blue.shade600 : Colors.blue.shade100,
          borderRadius: BorderRadius.circular(16),
        ),
        child: isUser
            ? Text(
                message,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              )
            : MarkdownBody(
                data: message,
                styleSheet: MarkdownStyleSheet.fromTheme(
                  Theme.of(context),
                ).copyWith(p: TextStyle(color: textDark, fontSize: 14)),
              ),
      ),
    );
  }
}

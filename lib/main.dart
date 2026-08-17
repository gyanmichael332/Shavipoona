import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'Homepage.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (error) {
    // Firebase couldn't start — usually because Firestore hasn't been
    // created in the console yet, firebase_options.dart doesn't match
    // this project, or the web app isn't registered in Firebase. Show a
    // readable screen instead of the raw TypeError crash.
    runApp(_FirebaseInitErrorApp(error: error));
    return;
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFE40C51),
      ),
      home: const UserHomepage(),
    );
  }
}

/// Shown instead of a bare crash screen when [Firebase.initializeApp] throws.
/// Keeps the failure readable and points at the most common causes.
class _FirebaseInitErrorApp extends StatelessWidget {
  final Object error;

  const _FirebaseInitErrorApp({required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFFF6F5F3),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_rounded,
                      size: 48, color: Colors.redAccent),
                  const SizedBox(height: 16),
                  const Text(
                    'Firebase failed to start',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$error',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Things to check:',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        SizedBox(height: 8),
                        Text('1. A Firestore database has been created in the '
                            'Firebase console (Build → Firestore Database → '
                            'Create database).'),
                        SizedBox(height: 6),
                        Text('2. firebase_options.dart was generated for '
                            'this exact project (run "flutterfire configure" '
                            'if unsure).'),
                        SizedBox(height: 6),
                        Text('3. A Web app is registered under Project '
                            'settings → General → Your apps.'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
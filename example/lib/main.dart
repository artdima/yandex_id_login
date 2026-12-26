import 'package:flutter/material.dart';

void main() {
  runApp(const ExampleApp());
}

/// Demo application for the yandex_id_login plugin.
class ExampleApp extends StatelessWidget {
  /// Creates the demo application.
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('yandex_id_login example')),
        body: const Center(child: Text('The sign-in demo is not ready yet.')),
      ),
    );
  }
}

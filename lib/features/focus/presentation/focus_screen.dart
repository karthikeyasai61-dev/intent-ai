import 'package:flutter/material.dart';
import 'package:regain_ai/core/widgets/state_views.dart';

class FocusScreen extends StatelessWidget {
  const FocusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Focus')),
      body: const AppEmptyView(
        icon: Icons.timer_outlined,
        title: 'Focus Timer',
        subtitle: 'Select a planner task or start a deep-work session.',
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:regain_ai/core/widgets/state_views.dart';

class PlannerScreen extends StatelessWidget {
  const PlannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Planner')),
      body: const AppEmptyView(
        icon: Icons.calendar_today_outlined,
        title: 'No Study Roadmap Yet',
        subtitle: 'Analyze your résumé in Career first, then generate a 30/60/90-day roadmap.',
      ),
    );
  }
}

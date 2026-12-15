import 'package:flutter/material.dart';
import 'package:regain_ai/core/widgets/state_views.dart';

class CareerScreen extends StatelessWidget {
  const CareerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Career')),
      body: const AppEmptyView(
        icon: Icons.description_outlined,
        title: 'Upload Your Résumé',
        subtitle: 'Upload a PDF résumé to extract skills and analyze gaps for your target role.',
      ),
    );
  }
}

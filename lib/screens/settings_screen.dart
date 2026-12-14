import 'package:flutter/material.dart';

import '../widgets/home_registration_flow.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.onSelectTab,
    required this.refreshToken,
  });

  final ValueChanged<int> onSelectTab;
  final int refreshToken;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('設定')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: HomeRegistrationFlow(
          onSelectTab: onSelectTab,
          refreshToken: refreshToken,
        ),
      ),
    );
  }
}

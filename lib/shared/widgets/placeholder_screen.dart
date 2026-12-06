import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import 'neon_background.dart';
import 'state_views.dart';

/// Temporary screen for routes whose feature is built in a later phase
/// (docs/IMPLEMENTATION_ROADMAP.md). Keeps navigation testable end to end.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(title)),
      body: NeonBackground(
        child: SafeArea(
          child: AppMessageView(
            icon: icon,
            title: l10n.comingSoonTitle,
            message: l10n.comingSoonMessage,
          ),
        ),
      ),
    );
  }
}

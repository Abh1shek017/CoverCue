import 'package:material_ui/material_ui.dart';

import 'empty_state_view.dart';

class PhasePlaceholderScreen extends StatelessWidget {
  const PhasePlaceholderScreen({
    required this.title,
    required this.description,
    required this.icon,
    super.key,
  });

  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: EmptyStateView(
          icon: icon,
          title: title,
          message: description,
        ),
      ),
    );
  }
}

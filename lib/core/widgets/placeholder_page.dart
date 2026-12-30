import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Temporary page for screens that are not built yet.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.title, this.next});

  final String title;

  /// Route to continue to, so the flow can be clicked through.
  final String? next;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Spacer(),
            Text(title, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text('Coming soon', style: Theme.of(context).textTheme.bodySmall),
            const Spacer(),
            if (next != null)
              FilledButton(
                onPressed: () => context.push(next!),
                child: const Text('Continue'),
              ),
          ],
        ),
      ),
    );
  }
}

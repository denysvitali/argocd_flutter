import 'package:argocd_flutter/core/api/operation.dart';
import 'package:argocd_flutter/core/services/app_controller.dart';
import 'package:flutter/material.dart';

/// All sync entry points, including swipe gestures, use the same confirmation.
Future<bool> requestSync(
  BuildContext context,
  AppController controller,
  String name,
) async {
  var revision = '';
  var prune = false;
  var dryRun = false;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        scrollable: true,
        title: const Text('Sync Application'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Revision (optional)',
                hintText: 'Use configured target',
              ),
              onChanged: (value) => revision = value.trim(),
              autocorrect: false,
            ),
            CheckboxListTile(
              value: dryRun,
              onChanged: (value) => setState(() => dryRun = value == true),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: const Text('Dry run'),
              subtitle: const Text('Simulate without applying changes.'),
            ),
            CheckboxListTile(
              value: prune,
              onChanged: (value) => setState(() => prune = value == true),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: const Text('Prune'),
              subtitle: const Text('Remove resources missing from the target.'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              dryRun
                  ? 'Dry run'
                  : prune
                  ? 'Sync and prune'
                  : 'Sync',
            ),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  try {
    if (!prune && !dryRun && revision.isEmpty) {
      await controller.syncApplication(name);
    } else {
      await controller.execute(
        appCall(
          Op.sync,
          name,
          data: {
            'prune': prune,
            'dryRun': dryRun,
            if (revision.isNotEmpty) 'revision': revision,
          },
        ),
      );
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            dryRun
                ? 'Dry run requested for $name.'
                : 'Sync requested for $name.',
          ),
        ),
      );
    }
    return true;
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
    return false;
  }
}

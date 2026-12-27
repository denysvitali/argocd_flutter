import 'package:argocd_flutter/core/api/operation.dart';
import 'package:argocd_flutter/core/utils/json_parsing.dart';
import 'package:argocd_flutter/core/utils/time_format.dart';
import 'package:argocd_flutter/ui/app_colors.dart';
import 'package:argocd_flutter/ui/design_tokens.dart';
import 'package:argocd_flutter/ui/shared_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'tool_actions.dart';
import 'tool_forms.dart';

class ToolMenu extends StatelessWidget {
  const ToolMenu({super.key, required this.calls});
  final List<ApiCall> calls;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final groups = <String, List<ApiCall>>{};
    for (final call in calls) {
      final op = call.op;
      final group = op.destructive
          ? 'Danger zone'
          : op.mutation
          ? 'Manage'
          : 'Inspect';
      groups.putIfAbsent(group, () => []).add(call);
    }
    return Column(
      children: [
        for (final group in groups.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: GroupedList(
              header: groups.length == 1 ? null : group.key,
              dividerIndent: 52,
              children: [
                for (final call in group.value)
                  GroupedRow(
                    leading: Icon(
                      toolIcon(call.op),
                      size: 21,
                      color: call.op.destructive
                          ? scheme.error
                          : scheme.primary,
                    ),
                    title: call.op.title,
                    destructive: call.op.destructive,
                    onTap: () => Navigator.pop(context, call),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

String eventDate(Json item) => parseString(
  item['lastTimestamp'] ??
      item['eventTime'] ??
      parseMap(item['metadata'])['creationTimestamp'],
);

class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event});
  final Json event;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final obj = parseMap(event['involvedObject']);
    final date = eventDate(event);
    final warning = event['type'] == 'Warning';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  warning ? Icons.warning_amber_rounded : Icons.history,
                  size: 19,
                  color: warning
                      ? AppColors.warning
                      : theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    parseString(event['reason'], fallback: 'Event'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (date.isNotEmpty)
                  Text(
                    formatRelativeTime(date),
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
            if (obj.isNotEmpty)
              Text(
                [obj['kind'], obj['name']].whereType<String>().join(' / '),
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: 8),
            SelectableText(parseString(event['message'])),
          ],
        ),
      ),
    );
  }
}

class ToolRecord extends StatelessWidget {
  const ToolRecord({
    super.key,
    required this.title,
    required this.data,
    this.tools = const [],
    this.onAction,
  });
  final String title;
  final Json data;
  final List<ApiCall> tools;
  final ValueChanged<ApiCall>? onAction;

  @override
  Widget build(BuildContext context) {
    final info = parseMap(data['info']);
    final state = parseMap(info['connectionState'] ?? data['connectionState']);
    final status = parseString(state['status']);
    final subtitle = [
      data['server'],
      data['repo'],
      data['description'],
      data['url'],
      data['certType'],
      data['owner'],
      parseMap(data['metadata'])['namespace'],
      data['schedule'],
      data['type'],
      data['version'],
      if (status.isNotEmpty) status,
      state['message'],
      if (data['disabled'] == true || data['enabled'] == false) 'Disabled',
      if (info['applicationsCount'] != null)
        '${info['applicationsCount']} applications',
    ].whereType<String>().where((s) => s.isNotEmpty && s != title).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GroupedList(
        children: [
          GroupedRow(
            title: title,
            subtitle: subtitle,
            leading: status.isEmpty
                ? null
                : StatusDot(
                    color: status == 'Successful'
                        ? AppColors.healthy
                        : status == 'Failed'
                        ? AppColors.degraded
                        : AppColors.unknown,
                  ),
            onTap: () async {
              final selected = await Navigator.push<ApiCall>(
                context,
                MaterialPageRoute(
                  builder: (context) => Scaffold(
                    appBar: AppBar(title: Text(title)),
                    body: SafeArea(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 820),
                          child: ListView(
                            padding: kPagePadding,
                            children: [
                              if (tools.isNotEmpty) ...[
                                ToolMenu(calls: tools),
                                const SizedBox(height: 20),
                              ],
                              ...recordFields(data),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
              if (context.mounted && selected != null) onAction?.call(selected);
            },
          ),
        ],
      ),
    );
  }
}

Iterable<Widget> recordFields(Json record) sync* {
  final fields = <Widget>[];
  final sections = <Widget>[];
  for (final entry in record.entries) {
    final value = entry.value;
    final title = entry.key.replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'),
      (m) => '${m[1]} ${m[2]}',
    );
    final label = title.isEmpty
        ? 'Value'
        : '${title[0].toUpperCase()}${title.substring(1)}';
    if (value is List || value is Map || entry.key == 'manifest') {
      final plainList =
          value is List && value.every((dynamic item) => item is String);
      final content = plainList
          ? (value.isEmpty ? 'None' : value.join('\n'))
          : pretty.convert(value);
      sections.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: SectionCard(
            title: label,
            trailing: Builder(
              builder: (context) => IconButton(
                tooltip: 'Copy $label',
                icon: const Icon(Icons.copy_rounded, size: 18),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: content));
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('$label copied.')));
                  }
                },
              ),
            ),
            child: SelectableText(
              content,
              style: const TextStyle(fontFamily: AppFonts.mono, fontSize: 12.5),
            ),
          ),
        ),
      );
      continue;
    }
    final text = switch (value) {
      true => 'Yes',
      false => 'No',
      null => '—',
      _ => value.toString(),
    };
    final uri = Uri.tryParse(text);
    final link =
        uri != null &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        ['http', 'https'].contains(uri.scheme);
    fields.add(
      Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(text),
                  ],
                ),
              ),
              if (link)
                IconButton(
                  tooltip: 'Open in browser',
                  icon: const Icon(Icons.open_in_new_rounded),
                  onPressed: () async {
                    try {
                      if (await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      )) {
                        return;
                      }
                    } on Exception {
                      /* Keep the URL selectable when no browser is available. */
                    }
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not open this link.'),
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
  if (fields.isNotEmpty) {
    yield Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GroupedList(children: fields),
    );
  }
  yield* sections;
}

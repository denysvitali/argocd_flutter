import 'dart:async';
import 'dart:convert';

import 'package:argocd_flutter/core/api/operation.dart';
import 'package:argocd_flutter/core/services/app_controller.dart';
import 'package:argocd_flutter/core/utils/json_parsing.dart';
import 'package:argocd_flutter/ui/error_retry_widget.dart';
import 'package:argocd_flutter/ui/search_field.dart';
import 'package:argocd_flutter/ui/shared_widgets.dart';
import 'package:flutter/material.dart';

import 'tool_actions.dart';
import 'tool_editor.dart';
import 'tool_forms.dart';
import 'tool_results.dart';

Future<bool?> openTool(
  BuildContext context,
  AppController controller,
  ApiCall call, {
  String target = '',
  Json seed = const {},
}) => Navigator.push<bool>(
  context,
  MaterialPageRoute(
    builder: (_) => _ToolScreen(
      controller: controller,
      call: call,
      target: target,
      seed: seed,
    ),
  ),
);

Future<ApiCall?> chooseTool(
  BuildContext context,
  String title,
  List<ApiCall> calls,
) => showModalBottomSheet<ApiCall>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: title),
          ToolMenu(calls: calls),
        ],
      ),
    ),
  ),
);

class _ToolScreen extends StatefulWidget {
  const _ToolScreen({
    required this.controller,
    required this.call,
    required this.target,
    required this.seed,
  });
  final AppController controller;
  final ApiCall call;
  final String target;
  final Json seed;
  @override
  State<_ToolScreen> createState() => _ToolScreenState();
}

class _ToolScreenState extends State<_ToolScreen> {
  Op get op => widget.call.op;
  final search = TextEditingController();
  StreamSubscription<Json>? subscription;
  final updates = <Json>[];
  Json? data;
  String? error;
  ToolForm? form;
  bool loading = false;
  bool watching = false;
  ApiCall? submitted;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    subscription?.cancel();
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (loading) return;
    setState(() {
      error = null;
      loading = true;
    });
    try {
      if (op.watch) {
        await subscription?.cancel();
        if (!mounted) return;
        watching = true;
        subscription = widget.controller
            .watch(widget.call)
            .listen(
              (event) {
                if (mounted) {
                  setState(() {
                    updates.insert(0, event);
                    if (updates.length > 50) updates.removeLast();
                  });
                }
              },
              onError: (Object e) {
                if (mounted) {
                  setState(() {
                    error = e.toString();
                    watching = false;
                  });
                }
              },
              onDone: () {
                if (mounted) setState(() => watching = false);
              },
              cancelOnError: true,
            );
        return;
      }
      var seed = widget.seed;
      if (op == Op.updateApp || op == Op.spec) {
        seed = await widget.controller.execute(appCall(Op.app, widget.target));
      } else if (op == Op.updateProject) {
        seed = await widget.controller.execute(
          ApiCall(Op.project, args: {'name': widget.target}),
        );
      }
      if (!mounted) return;
      form = formFor(widget.call, seed);
      if (form == null && !op.mutation) {
        final response = await widget.controller.execute(widget.call);
        if (mounted) data = response;
      }
    } catch (e) {
      if (mounted) error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> openChild(
    ApiCall call, {
    String target = '',
    Json seed = const {},
  }) async {
    final changed = await openTool(
      context,
      widget.controller,
      call,
      target: target,
      seed: seed,
    );
    if (mounted && changed == true) await load();
  }

  @override
  Widget build(BuildContext context) {
    final actions = collectionTools[op] ?? const <Op>[];
    final result = data;
    return Scaffold(
      appBar: AppBar(
        title: Text(op.title),
        actions: [
          if (actions.isNotEmpty)
            IconButton(
              tooltip: actions.first.title,
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => openChild(ApiCall(actions.first)),
            ),
          if (form != null && result != null && !op.mutation)
            IconButton(
              tooltip: 'Edit inputs',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => setState(() => data = null),
            ),
          if (op.watch && watching)
            IconButton(
              tooltip: 'Pause',
              onPressed: () {
                subscription?.cancel();
                setState(() => watching = false);
              },
              icon: const Icon(Icons.pause_rounded),
            )
          else if (op.watch || (!op.mutation && result != null && form == null))
            IconButton(
              tooltip: op.watch ? 'Resume' : 'Refresh',
              onPressed: loading ? null : load,
              icon: Icon(
                op.watch ? Icons.play_arrow_rounded : Icons.refresh_rounded,
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (loading) const LinearProgressIndicator(minHeight: 2),
                if (error != null)
                  Expanded(
                    child: SingleChildScrollView(
                      child: ErrorRetryWidget(message: error!, onRetry: load),
                    ),
                  )
                else if (op.watch) ...[
                  Padding(
                    padding: kPagePadding,
                    child: Text(
                      watching
                          ? 'Listening for changes · Latest 50'
                          : 'Paused · Tap play to reconnect',
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: kPagePadding,
                      itemCount: updates.length,
                      itemBuilder: (context, index) {
                        final event = updates[index];
                        final item = parseMap(
                          event['application'] ?? event['applicationSet'],
                        );
                        return ToolRecord(
                          title: [
                            event['type'] ?? 'Tree updated',
                            parseMap(item['metadata'])['name'],
                          ].whereType<String>().join(' · '),
                          data: event,
                        );
                      },
                    ),
                  ),
                ] else if (result != null)
                  Expanded(child: results(result))
                else if (!loading)
                  Expanded(
                    child: ToolEditor(
                      form: form,
                      call: widget.call,
                      target: widget.target,
                      controller: widget.controller,
                      onResult: (call, r) => setState(() {
                        submitted = call;
                        data = r;
                      }),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget results(Json response) {
    final collectionKey = switch (op) {
      Op.actions => 'actions',
      Op.plugins => 'plugins',
      Op.setTree => 'nodes',
      Op.generateSet => 'applications',
      Op.projectWindows => 'windows',
      Op.manifests || Op.localManifests => 'manifests',
      _ => 'items',
    };
    final isList =
        collectionTools.containsKey(op) ||
        const {
          Op.accounts,
          Op.services,
          Op.templates,
          Op.triggers,
          Op.plugins,
          Op.actions,
          Op.setTree,
          Op.generateSet,
          Op.appEvents,
          Op.projectEvents,
          Op.setEvents,
          Op.appLinks,
          Op.projectLinks,
          Op.resourceLinks,
          Op.globalProjects,
          Op.projectWindows,
          Op.repoApps,
          Op.charts,
          Op.localManifests,
          Op.manifests,
          Op.serverDiff,
        }.contains(op);
    if (!isList) {
      return ListView(
        padding: kPagePadding,
        children: [
          if (widget.target.isNotEmpty) SectionHeader(title: widget.target),
          if (response.containsKey('token')) ...[
            const Text('Copy this token now. It will not be shown again.'),
            const SizedBox(height: 16),
            SectionCard(child: SelectableText(parseString(response['token']))),
          ] else if (op == Op.canI)
            SectionCard(
              child: Text(
                response['value'] == 'yes' ? 'Allowed' : 'Denied',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            )
          else if (response.isEmpty)
            const SectionCard(child: Text('Request succeeded.'))
          else ...[
            if (op == Op.appWindows)
              SectionHeader(
                title: response['canSync'] == true
                    ? 'Sync allowed'
                    : 'Sync blocked',
              ),
            ...recordFields(response),
          ],
        ],
      );
    }
    final query = search.text.toLowerCase().trim();
    final all = parseList(response[collectionKey]);
    final items = all
        .where(
          (dynamic v) =>
              query.isEmpty || v.toString().toLowerCase().contains(query),
        )
        .toList();
    final events = const {
      Op.appEvents,
      Op.projectEvents,
      Op.setEvents,
    }.contains(op);
    if (events) {
      items.sort(
        (dynamic a, dynamic b) =>
            eventDate(parseMap(b)).compareTo(eventDate(parseMap(a))),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.target.isNotEmpty) SectionHeader(title: widget.target),
              if (op == Op.sets)
                Wrap(
                  spacing: 10,
                  children: [
                    for (final action in [Op.generateSet, Op.watchSets])
                      TextButton.icon(
                        icon: Icon(toolIcon(action)),
                        onPressed: () => openChild(ApiCall(action)),
                        label: Text(
                          action == Op.generateSet ? 'Preview' : 'Watch',
                        ),
                      ),
                  ],
                ),
              if (op == Op.serverDiff)
                SectionHeader(
                  title: response['modified'] == true
                      ? 'Changes detected'
                      : 'No changes',
                ),
              if (all.isNotEmpty)
                AppSearchField(
                  controller: search,
                  hint: 'Filter ${all.length} results',
                  onChanged: (_) => setState(() {}),
                ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? SingleChildScrollView(
                  padding: kPagePadding,
                  child: EmptyStateCard(
                    icon: Icons.inbox_outlined,
                    title: query.isEmpty ? 'No results' : 'No matches',
                    subtitle: query.isEmpty
                        ? 'Argo CD returned no entries.'
                        : 'Try another filter.',
                  ),
                )
              : ListView.builder(
                  padding: kPagePadding,
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final raw = items[index];
                    if (raw is String) {
                      try {
                        final manifest = parseMap(jsonDecode(raw));
                        final name = parseMap(manifest['metadata'])['name'];
                        return ToolRecord(
                          title:
                              "${manifest['kind'] ?? 'Manifest'} / ${name ?? index + 1}",
                          data: {'manifest': manifest},
                        );
                      } on FormatException {
                        return ToolRecord(
                          title: 'Manifest ${index + 1}',
                          data: {'manifest': raw},
                        );
                      }
                    }
                    final item = parseMap(raw);
                    if (events) return EventCard(event: item);
                    if (item.isEmpty) {
                      return ToolRecord(
                        title: 'Manifest ${index + 1}',
                        data: {'Content': items[index]},
                      );
                    }
                    final tools = itemTools(widget.call, item);
                    final title = _title(item);
                    final target = op == Op.sets
                        ? [
                            parseMap(item['metadata'])['namespace'],
                            title,
                          ].whereType<String>().join('/')
                        : op == Op.actions
                        ? '${widget.target} · $title'
                        : parseString(
                            item['server'] ?? item['repo'] ?? item['url'],
                            fallback: title,
                          );
                    return ToolRecord(
                      title: title,
                      data: item,
                      tools: tools,
                      onAction: (call) => openChild(
                        call,
                        target: target,
                        seed: {
                          ...item,
                          if (op == Op.repoApps) ...{
                            'repo': widget.call.args['repo'],
                            'project': widget.call.args['appProject'],
                            'revision': submitted?.args['revision'],
                          },
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

String _title(Json item) => parseString(
  item['displayName'] ??
      item['name'] ??
      parseMap(item['metadata'])['name'] ??
      item['title'] ??
      item['serverName'] ??
      item['server'] ??
      item['repo'] ??
      item['url'] ??
      item['keyID'] ??
      item['path'] ??
      item['kind'],
  fallback: 'Details',
);

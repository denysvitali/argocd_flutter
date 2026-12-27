import 'package:argocd_flutter/core/api/operation.dart';
import 'package:argocd_flutter/core/services/app_controller.dart';
import 'package:argocd_flutter/ui/app_colors.dart';
import 'package:argocd_flutter/ui/search_field.dart';
import 'package:argocd_flutter/ui/shared_widgets.dart';
import 'package:flutter/material.dart';

import 'tool_screen.dart';

typedef Destination = (Op, IconData, String);

const destinations = <String, List<Destination>>{
  'Delivery': [
    (Op.sets, Icons.layers_outlined, 'Generators, templates and events'),
    (Op.clusters, Icons.dns_outlined, 'Destinations and connection health'),
    (Op.repos, Icons.account_tree_outlined, 'Git, Helm and OCI sources'),
    (Op.watchApps, Icons.sensors_rounded, 'Live deployment changes'),
  ],
  'Access and trust': [
    (Op.userInfo, Icons.person_outline, 'Session identity and groups'),
    (Op.canI, Icons.rule_rounded, 'Test access to a specific resource'),
    (Op.accounts, Icons.people_outline, 'Local accounts, passwords and tokens'),
    (Op.credentials, Icons.key_rounded, 'Shared repository access'),
    (
      Op.certificates,
      Icons.verified_user_outlined,
      'TLS certificates and SSH hosts',
    ),
    (Op.keys, Icons.fingerprint, 'Commit signature verification'),
  ],
  'Source hydration': [
    (
      Op.writeRepos,
      Icons.drive_file_move_outlined,
      'Destinations for generated manifests',
    ),
    (Op.writeCredentials, Icons.vpn_key_outlined, 'Shared push access'),
  ],
  'Notifications': [
    (Op.services, Icons.notifications_outlined, 'Configured delivery channels'),
    (Op.templates, Icons.article_outlined, 'Available messages'),
    (Op.triggers, Icons.bolt_outlined, 'Conditions for sending messages'),
  ],
  'Server': [
    (Op.settings, Icons.tune_rounded, 'Configuration and capabilities'),
    (Op.plugins, Icons.extension_outlined, 'Installed plugins'),
    (Op.version, Icons.info_outline, 'Build and component versions'),
  ],
};

bool matchesDestination(Destination item, String query) =>
    '${item.$1.title} ${item.$3}'.toLowerCase().contains(query);

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, required this.controller});
  final AppController controller;
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = search.text.trim().toLowerCase();
    final sections = <Widget>[];
    for (final entry in destinations.entries) {
      final items = entry.value.where(
        (item) => matchesDestination(item, query),
      );
      if (items.isEmpty) continue;
      sections.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(title: entry.key),
            GroupedList(
              dividerIndent: 62,
              children: [
                for (final item in items)
                  DestinationRow(
                    item: item,
                    onTap: () =>
                        openTool(context, widget.controller, ApiCall(item.$1)),
                  ),
              ],
            ),
          ],
        ),
      );
    }
    return ListView(
      padding: kPagePadding,
      children: [
        AppPageHeader(
          title: 'Explore',
          subtitle: widget.controller.session?.serverUrl,
          bottom: AppSearchField(
            controller: search,
            hint: 'Find a service or tool',
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 20),
        if (sections.isEmpty)
          const EmptyStateCard(
            icon: Icons.search_off,
            title: 'No matching tools',
            subtitle: 'Try a service name like Git or clusters.',
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return Wrap(
              runSpacing: 24,
              spacing: 20,
              children: [
                for (final section in sections)
                  SizedBox(
                    width: width >= 740 ? (width - 20) / 2 : width,
                    child: section,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class DestinationRow extends StatelessWidget {
  const DestinationRow({super.key, required this.item, required this.onTap});
  final Destination item;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GroupedRow(
    title: item.$1.title,
    subtitle: item.$3,
    leading: IconWell(icon: item.$2, color: AppColors.teal, size: 32),
    onTap: onTap,
  );
}

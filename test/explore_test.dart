import 'package:argocd_flutter/core/api/operation.dart';
import 'package:argocd_flutter/core/models/app_session.dart';
import 'package:argocd_flutter/core/services/argocd_api.dart';
import 'package:argocd_flutter/core/services/session_storage.dart';
import 'package:argocd_flutter/features/explore/tool_actions.dart';
import 'package:argocd_flutter/features/explore/tool_forms.dart';
import 'package:argocd_flutter/ui/app_root.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

class _Api extends FakeArgoCdApi implements ArgoOperations {
  _Api() : super.withSeedData();
  final calls = <ApiCall>[];
  @override
  Future<Json> execute(AppSession session, ApiCall call) async {
    calls.add(call);
    return switch (call.op) {
      Op.clusters => {
        'items': [
          {
            'name': 'Production',
            'server': 'https://prod.example.com',
            'connectionState': {'status': 'Successful'},
          },
        ],
      },
      Op.appEvents => {
        'items': [
          {'reason': 'Synced', 'message': 'Deployed v2'},
        ],
      },
      _ => <String, dynamic>{},
    };
  }

  @override
  Stream<Json> watch(AppSession session, ApiCall call) => const Stream.empty();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'A server saved for next time never receives the active token',
    () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final storage = SecureSessionStorage();
      await storage.saveSession(testSession);
      await storage.saveLastServerUrl('https://other.example.com');
      expect((await storage.loadSession())?.serverUrl, testSession.serverUrl);
      await storage.clearSession();
      expect(await storage.loadSession(), isNull);
      expect(await storage.loadLastServerUrl(), 'https://other.example.com');
    },
  );

  test('Project denial is isolated from application access', () async {
    final controller = await createAuthenticatedController(
      api: FakeArgoCdApi(
        applications: [seedApp],
        fetchProjectsError: const ArgoCdException('Forbidden', status: 403),
      ),
    );
    expect(controller.session, isNotNull);
    expect(controller.projectError, 'Forbidden');
    expect(controller.applicationError, isNull);
    expect(controller.applications.single.name, seedApp.name);
  });

  test('Resource actions bind both namespaces and support parameters', () {
    final parent = resourceTools('team/app', {
      'resourceName': 'svc',
      'namespace': 'prod',
      'version': 'v1',
      'kind': 'Deployment',
    }).first;
    expect(itemTools(parent, {'name': 'restart', 'disabled': true}), isEmpty);
    final item = {
      'name': 'scale',
      'params': [
        {'name': 'replicas'},
      ],
    };
    final action = itemTools(parent, item).single;
    final request = formFor(action, item)!.submit({'replicas': '2'});
    expect(request.query, isEmpty);
    expect(request.body, {
      ...parent.args,
      'action': 'scale',
      'resourceActionParameters': [
        {'name': 'replicas', 'value': '2'},
      ],
    });
    expect(parent.query['namespace'], 'prod');
    expect(parent.query['appNamespace'], 'team');
  });

  test('An empty certificate selector cannot delete all certificates', () {
    expect(
      itemTools(const ApiCall(Op.certificates), {
        'serverName': '*',
        'certType': 'https',
      }),
      isEmpty,
    );
    expect(itemTools(const ApiCall(Op.certificates), {}), isEmpty);
  });

  Future<_Api> pumpShell(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = _Api();
    final controller = await createAuthenticatedController(api: api);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightAppTheme(),
        home: HomeShell(
          controller: controller,
          themeController: createTestThemeController(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return api;
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Explore loads on demand and confirms the exact cluster before mutation',
    (tester) async {
      final api = await pumpShell(tester);
      await tap(tester, 'Explore');
      expect(api.calls, isEmpty);
      await tap(tester, 'Clusters');
      await tap(tester, 'Production');
      await tap(tester, 'Disconnect cluster');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(api.calls.single.op, Op.clusters);
      await tap(tester, 'Cancel');
      expect(api.calls, hasLength(1));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      await tap(tester, 'Confirm');
      expect(api.calls.map((c) => c.op), [
        Op.clusters,
        Op.deleteCluster,
        Op.clusters,
      ]);
      expect(api.calls[1].args['id.value'], 'https://prod.example.com');
    },
  );

  testWidgets('Health stats apply filters and More opens application events', (
    tester,
  ) async {
    final api = await pumpShell(tester);
    await tap(tester, 'Drifted');
    expect(find.text('0 of 1 applications'), findsOneWidget);
    await tap(tester, 'Clear');
    await tap(tester, seedApp.name);
    await tap(tester, 'More');
    await tap(tester, 'Events');
    expect(find.text('Deployed v2'), findsOneWidget);
    expect(api.calls.single.path, '/api/v1/applications/payments-api/events');
  });

  testWidgets('Project creation validates required fields before review', (
    tester,
  ) async {
    final api = await pumpShell(tester);
    await tap(tester, 'Projects');
    await tester.tap(find.byTooltip('New project'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text('Enter name'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'team-a');
    await tester.enterText(fields.at(2), 'https://example.com/project.git');
    await tester.enterText(fields.at(4), 'team-a');
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(api.calls, isEmpty);
    await tap(tester, 'Confirm');
    expect(api.calls.single.op, Op.createProject);
    expect(api.calls.single.body, {
      'project': {
        'metadata': {'name': 'team-a'},
        'spec': {
          'description': '',
          'sourceRepos': ['https://example.com/project.git'],
          'destinations': [
            {'server': 'https://kubernetes.default.svc', 'namespace': 'team-a'},
          ],
        },
      },
    });
  });

  testWidgets(
    'Small desktop sidebar can scroll to Explore and filter services',
    (tester) async {
      await pumpShell(tester);
      tester.view.physicalSize = const Size(1024, 360);
      await tester.pumpAndSettle();
      await tap(tester, 'Explore');
      await tester.enterText(find.byType(TextField), 'OCI');
      await tester.pumpAndSettle();
      expect(find.text('Repositories'), findsOneWidget);
      expect(find.text('Clusters'), findsNothing);
    },
  );

  testWidgets('Sync defaults are safe and dry run uses the selected revision', (
    tester,
  ) async {
    final api = await pumpShell(tester);
    await tap(tester, 'Apps');
    await tap(tester, seedApp.name);
    await tester.tap(find.byIcon(Icons.sync));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<Checkbox>(find.byType(Checkbox))
          .every((field) => field.value == false),
      isTrue,
    );
    await tester.enterText(find.byType(TextField), 'release');
    await tap(tester, 'Dry run');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(api.calls.single.op, Op.sync);
    expect(api.calls.single.body, {
      'prune': false,
      'dryRun': true,
      'revision': 'release',
    });
  });
}

import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

import '../reload_example.dart' as reload;

Future<ProcessResult> runExample(
  String program,
  Map<String, String> environment,
) async {
  final packages = await Isolate.packageConfig;
  return Process.run(
    Platform.resolvedExecutable,
    ['--packages=${packages!.toFilePath()}', program],
    environment: environment,
    includeParentEnvironment: false,
  );
}

void main() {
  test('examples keep credentials and additional section entries private',
      () async {
    const secrets = {
      'MYAPP_SLACK_BOT__TOKEN': 'xQ7!',
      'DEMO_SLACK_BOT__TOKEN': 'demo-token-never-print',
      'MYAPP_DATABASE_PASSWORD': 'database-never-print',
      'MYAPP_DATABASE_CONNECTION_PASSWORD': 'connection-never-print',
      'MYAPP_API_ENDPOINTS_PRIVATE': 'endpoint-never-print',
      'MYAPP_LOGGING_API__KEY': 'logging-never-print',
    };
    const expected = {
      'basic_usage.dart': 'Slack bot token configured: true',
      'underscore_demo.dart': 'Value: 321',
      'section_access.dart': 'connection.timeout: 30',
      'validation_example.dart': 'Validation collected 2 error(s)',
    };
    for (final program in expected.keys) {
      final result = await runExample(program, {
        ...secrets,
        'DEMO_DATABASE_MAX__CONNECTIONS': '321',
        'MYAPP_DATABASE_HOST': 'example.test',
      });
      expect(result.exitCode, 0, reason: program);
      final output = '${result.stdout}${result.stderr}';
      expect(output, contains(expected[program]!), reason: program);
      for (final value in secrets.values) {
        expect(output, isNot(contains(value)), reason: program);
      }
      if (program == 'validation_example.dart') {
        expect(output, isNot(contains('example.test')));
      }
    }
  });

  test('invalid settings fail by key without disclosing their value', () async {
    final result = await runExample(
      'validation_example.dart',
      {'MYAPP_LOGGING_LEVEL': 'private-invalid-level'},
    );
    expect(result.exitCode, 1);
    expect(result.stdout, contains('logging.level validation failed'));
    expect('${result.stdout}${result.stderr}',
        isNot(contains('private-invalid-level')));
  });

  test('partial and invalid reloads keep the active snapshot until success',
      () async {
    await expectLater(
      reload.main,
      prints('Initial port: 8080\n'
          'Reload rejected. Keeping port 8080.\n'
          'Reload rejected. Keeping port 8080.\n'
          'Updated port: 9090, verbose logging: true\n'),
    );
  });
}

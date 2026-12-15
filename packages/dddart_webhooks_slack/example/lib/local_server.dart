import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

/// Reject missing or blank credentials before opening a port.
String requireSigningSecret(String? secret) {
  if (secret == null || secret.trim().isEmpty) {
    throw StateError('Set SLACK_SIGNING_SECRET in the server environment.');
  }
  return secret;
}

/// Serve one callback locally, behind a public HTTPS proxy for live Slack.
Future<void> serveSlack(
    String path, Handler Function(String?) buildHandler) async {
  final Handler handler;
  try {
    handler = buildHandler(Platform.environment['SLACK_SIGNING_SECRET']);
  } on StateError {
    stderr.writeln('Set SLACK_SIGNING_SECRET in the server environment.');
    exitCode = 1;
    return;
  }
  final server =
      await shelf_io.serve(handler, InternetAddress.loopbackIPv4, 8080);
  try {
    print('Listening on http://127.0.0.1:${server.port}$path');
    print('For Slack, forward this path through a public HTTPS proxy.');
    print('Press Ctrl+C to stop');
    await ProcessSignal.sigint.watch().first;
  } finally {
    await server.close();
  }
}

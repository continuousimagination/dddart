import 'dart:io';

import 'package:logging/logging.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

/// Serve one demonstration on loopback. The printed commands use demo keys.
Future<void> serveLocal(Handler handler, String requestExample) async {
  final server =
      await shelf_io.serve(handler, InternetAddress.loopbackIPv4, 8080);
  // Only print the resource's own diagnostics, which include a local request ID.
  final subscription = Logger.root.onRecord
      .where((record) => record.loggerName == 'WebhookResource')
      .listen((record) => print(record.message));
  try {
    print('Server listening on http://127.0.0.1:${server.port}');
    print(requestExample);
    print('Press Ctrl+C to stop');
    await ProcessSignal.sigint.watch().first;
  } finally {
    await server.close();
    await subscription.cancel();
  }
}

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

/// The examples share one address for local sign-in and API requests.
const demoOrigin = 'http://127.0.0.1:8080';

/// Only accept connections from this machine.
Future<HttpServer> serveDemo(Handler handler) => shelf_io.serve(
    handler, InternetAddress.loopbackIPv4, Uri.parse(demoOrigin).port);

/// Each run starts a new session. Old demonstration tokens stop working.
String demoSigningKey() {
  final random = Random.secure();
  return base64UrlEncode(List.generate(32, (_) => random.nextInt(256)));
}

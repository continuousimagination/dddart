import 'dart:io';

import 'package:dddart_config/dddart_config.dart';

/// The running service reads only this immutable snapshot.
typedef Settings = ({int port, bool verbose});

Settings readSettings(Configuration source) {
  source.validate([
    ConfigRequirement(
      key: 'server.port',
      type: ConfigType.integer,
      validator: (value) {
        final port = value as int;
        if (port < 1 || port > 65535) throw ArgumentError('Invalid port');
        return port;
      },
    ),
    ConfigRequirement(key: 'logging.verbose', type: ConfigType.boolean),
  ]);
  return (
    port: source.getRequiredInt('server.port'),
    verbose: source.getRequiredBool('logging.verbose'),
  );
}

/// A mutable map simulates changes to an external configuration source.
/// Exporting a new variable in another shell cannot change a running process.
Future<void> main() async {
  final directory = await Directory.systemTemp.createTemp('dddart_config_');
  try {
    final file = File.fromUri(directory.uri.resolve('config.yaml'));
    await file.writeAsString('logging: {verbose: false}');
    final overrides = {'MYAPP_SERVER_PORT': '8080'};
    final source = Configuration([
      EnvironmentConfigProvider(prefix: 'MYAPP', environment: overrides),
      YamlConfigProvider(file.path),
    ]);

    var active = readSettings(source);
    print('Initial port: ${active.port}');

    Future<bool> refresh() async {
      try {
        // Providers reload in order. Even if a later provider fails, earlier
        // changes may already be visible through source.
        await source.reload();
        final candidate = readSettings(source);
        active = candidate;
        // Apply the changes to the service here, e.g. adjust its log level.
        return true;
      } on ConfigException {
        print('Reload rejected. Keeping port ${active.port}.');
        return false;
      }
    }

    // The port override changes, then the second provider fails to parse.
    overrides['MYAPP_SERVER_PORT'] = '9090';
    await file.writeAsString('logging: [');
    if (await refresh() || active.port != 8080 || active.verbose) {
      throw StateError('A partial reload reached the service');
    }

    // Both providers now load, but application validation rejects the port.
    await file.writeAsString('logging: {verbose: true}');
    overrides['MYAPP_SERVER_PORT'] = '70000';
    if (await refresh() || active.port != 8080 || active.verbose) {
      throw StateError('Invalid settings reached the service');
    }

    overrides['MYAPP_SERVER_PORT'] = '9090';
    if (!await refresh() || active.port != 9090 || !active.verbose) {
      throw StateError('Valid settings did not reach the service');
    }
    print('Updated port: ${active.port}, verbose logging: ${active.verbose}');
  } finally {
    await directory.delete(recursive: true);
  }
}

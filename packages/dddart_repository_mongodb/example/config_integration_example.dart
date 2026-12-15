// ignore_for_file: avoid_print

import 'dart:io';

import 'package:dddart_config/dddart_config.dart';
import 'package:dddart_repository_mongodb/dddart_repository_mongodb.dart';
import 'lib/domain/user.dart';

/// Configuration integration example demonstrating dddart_config usage.
///
/// This example shows:
/// - Loading MongoDB configuration from a YAML file
/// - Creating connection from config values
/// - Using environment variables for sensitive data
/// - Configuration file structure
///
/// Prerequisites:
/// - A disposable MongoDB instance, defaulting to localhost:27017
/// - Optional config.yaml file or MONGODB_ environment settings (see below)
Future<void> main() async {
  print('=== Configuration Integration Example ===\n');

  MongoConnection? connection;
  var connectionOpened = false;
  try {
    print('1. Loading MongoDB settings from the environment, optional YAML '
        'and local defaults...');
    final config = await _loadConfiguration();
    print('   ✓ Configuration loaded\n');

    // Step 2: Create connection from config
    print('2. Creating MongoDB connection from config...');
    connection = _createConnectionFromConfig(config);
    print('   ✓ Connection created');

    // Step 3: Open connection
    print('3. Opening connection...');
    await connection.open();
    connectionOpened = true;
    print('   ✓ Connected to MongoDB\n');

    // Step 4: Use repository
    print('4. Using repository...');
    final userRepo = UserMongoRepository(connection.database);

    final user = User(
      firstName: 'Config',
      lastName: 'User',
      email: 'config.user@example.com',
    );

    await userRepo.save(user);
    print('   ✓ User saved: ${user.fullName}');

    final retrieved = await userRepo.getById(user.id);
    print('   ✓ User retrieved: ${retrieved.fullName}');

    await userRepo.deleteById(user.id);
    print('   ✓ User deleted\n');

    print('\n=== Example completed successfully ===');
  } catch (_) {
    // Driver and parser errors can contain credentials or configuration.
    stderr.writeln('Check the local MongoDB service, MONGODB_ variables and '
        'config.yaml if present.');
    exitCode = 1;
  } finally {
    if (connectionOpened) {
      print('\n5. Closing connection...');
      await connection!.close();
      print('   ✓ Connection closed');
    }
  }
}

/// Loads configuration from file or creates default configuration.
Future<Configuration> _loadConfiguration() async {
  // Environment wins over file configuration. Invalid existing YAML fails;
  // only an absent file falls back to the connection defaults below.
  final providers = <ConfigProvider>[
    EnvironmentConfigProvider(
      environment: Map<String, String>.fromEntries(
        Platform.environment.entries.where(
          (entry) => entry.key.startsWith('MONGODB_'),
        ),
      ),
    ),
    if (File('config.yaml').existsSync()) YamlConfigProvider('config.yaml'),
  ];
  return Configuration(providers);
}

/// Creates a MongoDB connection from configuration.
MongoConnection _createConnectionFromConfig(Configuration config) {
  // Extract connection parameters with defaults
  final host = config.getString('mongodb.host') ?? 'localhost';
  final portStr = config.getString('mongodb.port') ?? '27017';
  final port = int.parse(portStr);
  final database = config.getString('mongodb.database') ?? 'dddart_example';

  // Optional authentication
  final username = config.getString('mongodb.username');
  final password = config.getString('mongodb.password');

  // Optional TLS settings
  final tlsStr = config.getString('mongodb.tls') ?? 'false';
  final tls = tlsStr.toLowerCase() == 'true';

  final tlsAllowInvalidStr =
      config.getString('mongodb.tlsAllowInvalidCertificates') ?? 'false';
  final tlsAllowInvalidCertificates =
      tlsAllowInvalidStr.toLowerCase() == 'true';

  // Optional auth source
  final authSource = config.getString('mongodb.authSource');

  return MongoConnection(
    host: host,
    port: port,
    databaseName: database,
    username: username,
    password: password,
    tls: tls,
    tlsAllowInvalidCertificates: tlsAllowInvalidCertificates,
    authSource: authSource,
  );
}

/*
Example config.yaml file:

# MongoDB Configuration
mongodb:
  host: localhost
  port: 27017
  database: dddart_example
  
  # For authentication set MONGODB_USERNAME and MONGODB_PASSWORD in the environment.
  # authSource: admin
  
  # Optional verified TLS settings; DocumentDB compatibility is not tested
  # tls: true
  # tlsAllowInvalidCertificates: false

# Environment Variables Example:
# YAML values are literal; ${...} is not interpolated by the provider.
# Set MONGODB_HOST, MONGODB_PORT, MONGODB_DATABASE, MONGODB_USERNAME and
# MONGODB_PASSWORD in the process environment to override this file.
*/

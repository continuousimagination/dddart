import 'dart:convert';
import 'dart:io' show ProcessSignal;

import 'package:dddart/dddart.dart';
import 'package:dddart_rest/dddart_rest.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:shelf/shelf.dart';

import 'lib/demo_server.dart';
import 'lib/json_serializer_support.dart';

/// Example showing how to add custom routes to HttpServer alongside CRUD endpoints.
///
/// This demonstrates:
/// - Using HttpServer for convenient CRUD resource registration
/// - Adding custom routes (health checks, metrics, custom handlers, etc.)
/// - Running everything on a single port
/// - Keeping the convenience of registerResource() while adding flexibility
///
/// Note: This example shows generic custom routes. If you want to add webhooks,
/// you can use the same pattern with WebhookResource from dddart_webhooks package.

void main() async {
  // Set up CRUD resources
  final userRepository = InMemoryUserRepository();
  final userResource = CrudResource<User, UuidValue, void>(
    path: '/users',
    repository: userRepository,
    serializer: UserSerializer(),
    collectionHandler: (repository, _, skip, take, __) {
      return (repository as InMemoryUserRepository).listPage(
        skip: skip,
        take: take,
      );
    },
  );

  // Create HTTP server
  final server = HttpServer(port: 8080);

  // Register CRUD resources (creates 5 routes automatically)
  server.registerResource(userResource);

  // Add custom routes
  server.addRoute('POST', '/events', _handleCustomEvent);

  // Add a health check endpoint
  server.addRoute('GET', '/health', _handleHealthCheck);

  // Start the server
  final listener = await serveDemo(server.buildHandler());
  print('✅ Server running on $demoOrigin');
  print('');
  print('REST CRUD endpoints:');
  print('  GET    /users       - List a user page');
  print('  GET    /users/:id   - Get user by ID');
  print('  POST   /users       - Create user');
  print('  PUT    /users/:id   - Update user');
  print('  DELETE /users/:id   - Delete user');
  print('');
  print('Custom endpoints:');
  print('  POST   /events  - Custom event handler');
  print('  GET    /health  - Health check');
  print('');
  print('Press Ctrl+C to stop');

  // Keep server running
  await ProcessSignal.sigint.watch().first;
  await listener.close(force: true);
  print('Server stopped');
}

/// Example custom event handler
Future<Response> _handleCustomEvent(Request request) async {
  await request.read().drain<void>();
  print('Received an event.');

  return Response.ok(
    jsonEncode({'status': 'received', 'message': 'Event processed'}),
    headers: {'Content-Type': 'application/json'},
  );
}

/// Health check handler
Future<Response> _handleHealthCheck(Request request) async {
  return Response.ok(
    jsonEncode(
      {'status': 'healthy', 'timestamp': DateTime.now().toIso8601String()},
    ),
    headers: {'Content-Type': 'application/json'},
  );
}

// User aggregate root for example
class User extends AggregateRoot<UuidValue> {
  User({required this.name, UuidValue? id, super.createdAt, super.updatedAt})
      : super(id: id ?? UuidValue.generate());
  final String name;
}

/// Example application-specific read adapter.
///
/// A production adapter would perform the ordering, pagination, and count in
/// its datastore. This in-memory implementation is only for the runnable
/// example.
final class InMemoryUserRepository extends InMemoryRepository<User, UuidValue> {
  Future<QueryResult<User>> listPage({
    required int skip,
    required int take,
  }) async {
    final users = getAllSync().toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return QueryResult(
      users.skip(skip).take(take).toList(),
      totalCount: users.length,
    );
  }
}

// User serializer for example
class UserSerializer extends ExampleJsonSerializer<User> {
  @override
  String serialize(User user, [SerializationConfig? config]) {
    return jsonEncode({
      'id': user.id.toString(),
      'name': user.name,
      'createdAt': user.createdAt.toIso8601String(),
      'updatedAt': user.updatedAt.toIso8601String(),
    });
  }

  @override
  User deserialize(String data, [SerializationConfig? config]) {
    final json = jsonDecode(data) as Map<String, dynamic>;
    return User(
      id: UuidValue.fromString(json['id'] as String),
      name: json['name'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}

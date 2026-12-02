import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_rest/src/authentication_handler.dart';
import 'package:dddart_rest/src/authentication_result.dart';
import 'package:dddart_rest/src/authorization_context.dart';
import 'package:dddart_rest/src/crud_resource.dart';
import 'package:dddart_rest/src/query_handler.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'json_serializer_test_support.dart';

// Test aggregate root
class TestUser extends AggregateRoot<UuidValue> {
  TestUser({
    required this.name,
    required this.email,
    UuidValue? id,
    super.createdAt,
    super.updatedAt,
  }) : super(id: id ?? UuidValue.generate());

  final String name;
  final String email;
}

// Test serializer
class TestUserSerializer extends TestJsonSerializer<TestUser> {
  @override
  String serialize(TestUser user, [SerializationConfig? config]) {
    return jsonEncode({
      'id': user.id.toString(),
      'name': user.name,
      'email': user.email,
      'createdAt': user.createdAt.toIso8601String(),
      'updatedAt': user.updatedAt.toIso8601String(),
    });
  }

  @override
  TestUser deserialize(String data, [SerializationConfig? config]) {
    final json = jsonDecode(data);
    return TestUser(
      id: UuidValue.fromString(json['id']),
      name: json['name'],
      email: json['email'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt: DateTime.parse(json['updatedAt']),
    );
  }
}

// Mock repository for testing
class MockRepository implements Repository<TestUser, UuidValue> {
  final Map<UuidValue, TestUser> _storage = {};

  @override
  Future<TestUser> getById(UuidValue id) async {
    final user = _storage[id];
    if (user == null) {
      throw RepositoryException(
        'User with ID $id not found',
        type: RepositoryExceptionType.notFound,
      );
    }
    return user;
  }

  @override
  Future<void> save(TestUser aggregate) => saveWithEvents(
        aggregate: aggregate,
        persist: () async {
          _storage[aggregate.id] = aggregate;
        },
      );

  @override
  Future<void> deleteById(UuidValue id) async {
    if (!_storage.containsKey(id)) {
      throw RepositoryException(
        'User with ID $id not found',
        type: RepositoryExceptionType.notFound,
      );
    }
    _storage.remove(id);
  }

  void clear() {
    _storage.clear();
  }
}

// Mock auth handler for testing
class MockAuthHandler implements AuthenticationHandler<String> {
  MockAuthHandler({
    this.shouldAuthenticate = true,
    this.errorMessage,
  });
  final bool shouldAuthenticate;
  final String? errorMessage;
  AuthenticationResult<String>? lastResult;

  @override
  Future<AuthenticationResult<String>> authenticate(Request request) async {
    if (shouldAuthenticate) {
      final result = AuthenticationResult<String>.success(
        userId: 'test-user-123',
        claims: 'test-claim',
      );
      lastResult = result;
      return result;
    } else {
      final result = AuthenticationResult<String>.failure(
        errorMessage ?? 'Authentication failed',
      );
      lastResult = result;
      return result;
    }
  }
}

// Helper to create test requests
Request createRequest({
  String method = 'GET',
  String path = '/users',
  Map<String, String>? headers,
  String? body,
}) {
  final uri = Uri.parse('http://localhost:8080$path');
  return Request(
    method,
    uri,
    headers: headers,
    body: body,
  );
}

void main() {
  late MockRepository repository;
  late TestUserSerializer serializer;
  late TestUser testUser;

  setUp(() {
    repository = MockRepository();
    serializer = TestUserSerializer();

    testUser = TestUser(
      id: UuidValue.fromString('123e4567-e89b-12d3-a456-426614174000'),
      name: 'John Doe',
      email: 'john@example.com',
      createdAt: DateTime.parse('2024-01-15T10:30:00Z'),
      updatedAt: DateTime.parse('2024-01-15T10:30:00Z'),
    );
  });

  group('CrudResource - Authentication', () {
    test('handleGetById returns 401 when authentication fails', () async {
      // Arrange
      final authHandler = MockAuthHandler(
        shouldAuthenticate: false,
        errorMessage: 'Invalid token',
      );
      final resource = CrudResource<TestUser, UuidValue, String>(
        path: '/users',
        repository: repository,
        serializer: serializer,
        authenticationHandler: authHandler,
      );
      await repository.save(testUser);
      final request = createRequest(path: '/users/${testUser.id}');

      // Act
      final response =
          await resource.handleGetById(request, testUser.id.toString());

      // Assert
      expect(response.statusCode, equals(401));
      final body = jsonDecode(await response.readAsString());
      expect(body['status'], equals(401));
      expect(body['title'], equals('Unauthorized'));
      expect(body['detail'], equals('Invalid token'));
    });

    test('handleGetById succeeds when authentication passes', () async {
      // Arrange
      final authHandler = MockAuthHandler();
      final resource = CrudResource<TestUser, UuidValue, String>(
        path: '/users',
        repository: repository,
        serializer: serializer,
        authenticationHandler: authHandler,
      );
      await repository.save(testUser);
      final request = createRequest(path: '/users/${testUser.id}');

      // Act
      final response =
          await resource.handleGetById(request, testUser.id.toString());

      // Assert
      expect(response.statusCode, equals(200));
    });

    test('handleCreate returns 401 when authentication fails', () async {
      // Arrange
      final authHandler = MockAuthHandler(shouldAuthenticate: false);
      final resource = CrudResource<TestUser, UuidValue, String>(
        path: '/users',
        repository: repository,
        serializer: serializer,
        authenticationHandler: authHandler,
      );
      final request = createRequest(
        method: 'POST',
        headers: {'content-type': 'application/json'},
        body: serializer.serialize(testUser),
      );

      // Act
      final response = await resource.handleCreate(request);

      // Assert
      expect(response.statusCode, equals(401));
    });

    test('handleUpdate returns 401 when authentication fails', () async {
      // Arrange
      final authHandler = MockAuthHandler(shouldAuthenticate: false);
      final resource = CrudResource<TestUser, UuidValue, String>(
        path: '/users',
        repository: repository,
        serializer: serializer,
        authenticationHandler: authHandler,
      );
      final request = createRequest(
        method: 'PUT',
        path: '/users/${testUser.id}',
        headers: {'content-type': 'application/json'},
        body: serializer.serialize(testUser),
      );

      // Act
      final response =
          await resource.handleUpdate(request, testUser.id.toString());

      // Assert
      expect(response.statusCode, equals(401));
    });

    test('handleDelete returns 401 when authentication fails', () async {
      // Arrange
      final authHandler = MockAuthHandler(shouldAuthenticate: false);
      final resource = CrudResource<TestUser, UuidValue, String>(
        path: '/users',
        repository: repository,
        serializer: serializer,
        authenticationHandler: authHandler,
      );
      await repository.save(testUser);
      final request = createRequest(
        method: 'DELETE',
        path: '/users/${testUser.id}',
      );

      // Act
      final response =
          await resource.handleDelete(request, testUser.id.toString());

      // Assert
      expect(response.statusCode, equals(401));
    });

    test('handleQuery returns 401 when authentication fails', () async {
      // Arrange
      final authHandler = MockAuthHandler(shouldAuthenticate: false);
      final resource = CrudResource<TestUser, UuidValue, String>(
        path: '/users',
        repository: repository,
        serializer: serializer,
        authenticationHandler: authHandler,
      );
      final request = createRequest();

      // Act
      final response = await resource.handleQuery(request);

      // Assert
      expect(response.statusCode, equals(401));
    });

    test('collection handler receives the authentication result', () async {
      final authHandler = MockAuthHandler();
      AuthorizedQuery<String>? receivedAuthResult;
      final resource = CrudResource<TestUser, UuidValue, String>(
        path: '/users',
        repository: repository,
        serializer: serializer,
        authenticationHandler: authHandler,
        collectionHandler: (repo, params, skip, take, authResult) async {
          receivedAuthResult = authResult;
          return QueryResult<TestUser>(const [], totalCount: 0);
        },
      );

      final response = await resource.handleQuery(createRequest());

      expect(response.statusCode, equals(200));
      expect(
        (receivedAuthResult!.caller as VerifiedCaller<String>).authentication,
        same(authHandler.lastResult),
      );
    });

    test('resource without auth handler allows unauthenticated access',
        () async {
      // Arrange
      final resource = CrudResource<TestUser, UuidValue, dynamic>(
        path: '/users',
        repository: repository,
        serializer: serializer,
      );
      await repository.save(testUser);
      final request = createRequest(path: '/users/${testUser.id}');

      // Act
      final response =
          await resource.handleGetById(request, testUser.id.toString());

      // Assert
      expect(response.statusCode, equals(200));
    });
  });
}

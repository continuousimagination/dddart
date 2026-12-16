// Example: Authorization with resource ownership
//
// This example demonstrates:
// - Implementing AuthorizationHandler for resource ownership
// - Protecting resources so users can only modify their own data
// - Combining authentication and authorization
// - Different authorization rules for different operations
//
// Run from this example directory: dart run authorization_example.dart
// Then test with curl using JWT tokens

import 'dart:async';
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_rest/dddart_rest.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:shelf/shelf.dart';

import 'lib/demo_server.dart';
import 'lib/json_serializer_support.dart';

// Domain model - Document owned by a user
class Document extends AggregateRoot<UuidValue> {
  Document({
    required super.id,
    super.createdAt,
    super.updatedAt,
    required this.title,
    required this.content,
    required this.ownerId,
    this.isPublic = false,
  });

  final String title;
  final String content;
  final String ownerId; // User ID who owns this document
  final bool isPublic;
}

// Custom JWT claims with user ID
class UserClaims {
  const UserClaims({
    required this.userId,
    required this.username,
    this.isAdmin = false,
  });

  final String userId;
  final String username;
  final bool isAdmin;

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'username': username,
        'isAdmin': isAdmin,
      };

  factory UserClaims.fromJson(Map<String, dynamic> json) => UserClaims(
        userId: json['userId'] as String,
        username: json['username'] as String,
        isAdmin: json['isAdmin'] as bool? ?? false,
      );
}

Document snapshotDocument(Document value) => Document(
      id: value.id,
      createdAt: value.createdAt,
      updatedAt: value.updatedAt,
      title: value.title,
      content: value.content,
      ownerId: value.ownerId,
      isPublic: value.isPublic,
    );

// New documents receive server timestamps, even if the request supplies them.
Document newDocument(Document proposal, Caller<UserClaims> caller) => Document(
      id: proposal.id,
      title: proposal.title,
      content: proposal.content,
      ownerId: proposal.ownerId,
      isPublic: proposal.isPublic,
    );

// This example needs atomic revision checks for ownership-based writes.
class DocumentRepository
    extends InMemoryConditionalRepository<Document, UuidValue> {
  DocumentRepository() : super(clone: snapshotDocument);
  final _ids = <UuidValue>{};
  @override
  Future<void> save(Document value) async {
    await super.save(value);
    _ids.add(value.id);
  }

  @override
  Future<String> saveConditional(
    Document value, {
    required ExpectedRevision expected,
  }) async {
    final revision = await super.saveConditional(value, expected: expected);
    _ids.add(value.id);
    return revision;
  }

  @override
  Future<void> deleteById(UuidValue id) async {
    await super.deleteById(id);
    _ids.remove(id);
  }

  @override
  Future<void> deleteConditional(
    UuidValue id, {
    required ExpectedRevision expected,
  }) async {
    await super.deleteConditional(id, expected: expected);
    _ids.remove(id);
  }

  Future<List<Document>> all() => Future.wait(_ids.map(getById));
}

// Query selection uses a verified scope, never a caller-supplied owner filter.
class DocumentScope implements QueryScope {
  const DocumentScope(this.claims);
  final UserClaims? claims;
  bool includes(Document document) =>
      document.isPublic ||
      (claims != null &&
          (claims!.isAdmin || document.ownerId == claims!.userId));
}

class DocumentAuthorizationHandler
    implements AuthorizationHandler<Document, UuidValue, UserClaims> {
  @override
  Future<AuthorizationResult> authorize(
    AuthorizationContext<Document, UuidValue, UserClaims> context,
  ) async {
    final claims = context.caller.claims;
    bool owns(Document document) =>
        claims != null && (claims.isAdmin || document.ownerId == claims.userId);
    final allowed = switch (context) {
      ReadContext<Document, UuidValue, UserClaims>() =>
        context.current.isPublic || owns(context.current),
      QueryContext<Document, UuidValue, UserClaims>() => true,
      CreateContext<Document, UuidValue, UserClaims>() =>
        claims != null && context.proposed.ownerId == claims.userId,
      UpdateContext<Document, UuidValue, UserClaims>() =>
        owns(context.current) &&
            context
                .proposed.createdAt
                .isAtSameMomentAs(context.current.createdAt) &&
            (claims!.isAdmin ||
                context.proposed.ownerId == context.current.ownerId),
      DeleteContext<Document, UuidValue, UserClaims>() => owns(context.current),
    };
    return allowed
        ? AuthorizationResult.allow(scope: DocumentScope(claims))
        : const AuthorizationResult.deny();
  }
}

Future<QueryResult<Document>> documentQuery(
  Repository<Document, UuidValue> repo,
  Map<String, String> filters,
  int skip,
  int take,
  AuthorizedQuery<UserClaims> authorization,
) async {
  final scope = authorization.scope as DocumentScope;
  final visible = (await (repo as DocumentRepository).all())
      .where(scope.includes)
      .where(
        (document) =>
            !filters.containsKey('ownerId') ||
            document.ownerId == filters['ownerId'],
      )
      .toList();
  return QueryResult(
    visible.skip(skip).take(take).toList(),
    totalCount: visible.length,
  );
}

// A GET snapshot can be edited and sent back as a complete replacement.
// The server chooses createdAt on creation and checks it on every update.
class DocumentSerializer extends ExampleJsonSerializer<Document> {
  @override
  Document deserialize(String data, [SerializationConfig? config]) {
    try {
      final json = jsonDecode(data) as Map<String, dynamic>;
      return Document(
        id: UuidValue.fromString(json['id'] as String),
        title: json['title'] as String,
        content: json['content'] as String,
        ownerId: json['ownerId'] as String,
        isPublic: json['isPublic'] as bool? ?? false,
        createdAt: json['createdAt'] == null
            ? null
            : DateTime.parse(json['createdAt'] as String),
        updatedAt: json['updatedAt'] == null
            ? null
            : DateTime.parse(json['updatedAt'] as String),
      );
    } on TypeError {
      throw const FormatException('Expected document details.');
    } on ArgumentError {
      throw const FormatException('Invalid document ID.');
    } on FormatException {
      throw const FormatException('Invalid document or timestamp.');
    }
  }

  @override
  String serialize(Document aggregate, [SerializationConfig? config]) {
    return jsonEncode({
      'id': aggregate.id.toString(),
      'title': aggregate.title,
      'content': aggregate.content,
      'ownerId': aggregate.ownerId,
      'isPublic': aggregate.isPublic,
      'createdAt': aggregate.createdAt.toUtc().toIso8601String(),
      'updatedAt': aggregate.updatedAt.toUtc().toIso8601String(),
    });
  }
}

Future<Handler> buildAuthorizationExample() async {
  // Create repositories
  final documentRepo = DocumentRepository();
  final refreshTokenRepo = InMemoryRefreshTokenRepository<RefreshToken>();
  final deviceCodeRepo = InMemoryDeviceCodeRepository<DeviceCode>(
    lifecycle: const StandardDeviceCodeLifecycle(),
  );

  // Seed test documents
  await _seedDocuments(documentRepo);

  // This represents the authoritative user directory for the example. The
  // handler reloads it for login and refresh, so changes are reflected in the
  // next access token and a removed user can no longer receive tokens.
  final claimsByUserId = <String, UserClaims>{
    'user-alice-id': const UserClaims(
      userId: 'user-alice-id',
      username: 'alice',
    ),
    'user-bob-id': const UserClaims(
      userId: 'user-bob-id',
      username: 'bob',
    ),
    'user-admin-id': const UserClaims(
      userId: 'user-admin-id',
      username: 'admin',
      isAdmin: true,
    ),
  };

  // Create authentication handler
  final authHandler = JwtAuthHandler<UserClaims, RefreshToken>(
    secret: demoSigningKey(),
    refreshTokenRepository: refreshTokenRepo,
    refreshTokenLifecycle: const StandardRefreshTokenLifecycle(),
    claimsLoader: (userId) async => claimsByUserId[userId],
    issuer: 'https://api.example.com',
    audience: 'example-app',
    accessTokenDuration: const Duration(minutes: 15),
    refreshTokenDuration: const Duration(days: 7),
    parseClaimsFromJson: UserClaims.fromJson,
    claimsToJson: (claims) => claims.toJson(),
  );

  // Create authorization handler
  final authzHandler = DocumentAuthorizationHandler();

  // Create auth endpoints
  final authEndpoints = AuthEndpoints(
    authHandler: authHandler,
    deviceCodeRepository: deviceCodeRepo,
    deviceCodeLifecycle: const StandardDeviceCodeLifecycle(),
    userValidator: (username, password) async {
      // Simplified user validation
      // In production, check against user database with proper password hashing
      if (username == 'alice' && password == 'password123') {
        return 'user-alice-id';
      }
      if (username == 'bob' && password == 'password456') {
        return 'user-bob-id';
      }
      if (username == 'admin' && password == 'admin123') {
        return 'user-admin-id';
      }
      return null;
    },
  );

  // Create HTTP server
  final server = HttpServer(port: 8080);

  // Register auth endpoints
  server.addRoute('POST', '/auth/login', authEndpoints.handleLogin);
  server.addRoute('POST', '/auth/refresh', authEndpoints.handleRefresh);
  server.addRoute('POST', '/auth/logout', authEndpoints.handleLogout);

  // Register protected document resource with authorization
  server.registerResource(
    CrudResource<Document, UuidValue, UserClaims>(
      path: '/documents',
      repository: documentRepo,
      serializer: DocumentSerializer(),
      preCreate: newDocument,
      authorizationSnapshot: snapshotDocument,
      authenticationHandler: authHandler,
      defaultPolicy: AccessPolicy.custom(
        authzHandler,
        authentication: AuthenticationRequirement.required,
      ),
      operationPolicies: {
        CrudOperation.read: AccessPolicy.custom(authzHandler),
        CrudOperation.query: AccessPolicy.custom(authzHandler),
      },
      collectionHandler: documentQuery,
      queryHandlers: {'ownerId': documentQuery},
    ),
  );

  // Register public health check
  server.addRoute('GET', '/health', (Request request) async {
    return Response.ok(
      jsonEncode({
        'status': 'healthy',
        'timestamp': DateTime.now().toIso8601String(),
      }),
      headers: {'Content-Type': 'application/json'},
    );
  });

  return server.buildHandler();
}

Future<void> main() async {
  await serveDemo(await buildAuthorizationExample());

  print('✓ Server running on $demoOrigin\n');
  print('This example demonstrates authorization with resource ownership.\n');
  print('Test users:');
  print('  - alice / password123 (regular user, owns doc-1 and doc-2)');
  print('  - bob / password456 (regular user, owns doc-3)');
  print('  - admin / admin123 (admin, can modify any document)');
  print('\nTry these commands:\n');
  print('# 1. Login as Alice');
  print('curl -X POST $demoOrigin/auth/login \\');
  print('  -H "Content-Type: application/json" \\');
  print('  -d \'{"username":"alice","password":"password123"}\'');
  print('\n# 2. Get Alice\'s documents (use token from step 1)');
  print('curl -i "$demoOrigin/documents?ownerId=user-alice-id" \\');
  print('  -H "Authorization: Bearer <alice_token>"');
  print('\n# 3. Filter by Bob as Alice. Expect 200, [] and X-Total-Count 0.');
  print('curl -i "$demoOrigin/documents?ownerId=user-bob-id" \\');
  print('  -H "Authorization: Bearer <alice_token>"');
  print('\n# Read the private document directly. Expect 403.');
  print(
      'curl -i $demoOrigin/documents/00000000-0000-0000-0000-000000000003 \\');
  print('  -H "Authorization: Bearer <alice_token>"');
  print('\n# 4. Edit a complete snapshot of Alice\'s document. Expect 200.');
  printEdit('00000000-0000-0000-0000-000000000001', 'alice');
  print('\n# 5. Try to update Bob\'s document as Alice (should fail with 403)');
  print('curl -i -X PUT $demoOrigin/documents/'
      '00000000-0000-0000-0000-000000000003 \\');
  print('  -H "Authorization: Bearer <alice_token>" \\');
  print('  -H "Content-Type: application/json" \\');
  print('  -d \'{"id":"00000000-0000-0000-0000-000000000003",'
      '"title":"Hacked","content":"Malicious",'
      '"ownerId":"user-bob-id"}\'');
  print('\n# 6. Login as admin and update any document (should succeed)');
  print('curl -X POST $demoOrigin/auth/login \\');
  print('  -H "Content-Type: application/json" \\');
  print('  -d \'{"username":"admin","password":"admin123"}\'');
  printEdit('00000000-0000-0000-0000-000000000003', 'admin');
  print('\nPress Ctrl+C to stop the server');
}

// jq changes only editable fields. Keep the ID, owner, visibility and timestamps.
void printEdit(String id, String caller) {
  print('url="$demoOrigin/documents/$id"');
  print('auth="Authorization: Bearer <${caller}_token>"');
  print(r'''curl -fsS "$url" -H "$auth" | \
  jq '.title = "Updated" | .content = "New content"' | \
  curl -i -X PUT "$url" -H "$auth" -H "Content-Type: application/json" --data-binary @-''');
}

Future<void> _seedDocuments(Repository<Document, UuidValue> repo) async {
  // Alice's documents
  await repo.save(
    Document(
      id: UuidValue.fromString('00000000-0000-0000-0000-000000000001'),
      title: 'Alice\'s First Document',
      content: 'This is Alice\'s private document',
      ownerId: 'user-alice-id',
      isPublic: false,
    ),
  );

  await repo.save(
    Document(
      id: UuidValue.fromString('00000000-0000-0000-0000-000000000002'),
      title: 'Alice\'s Public Document',
      content: 'This is Alice\'s public document',
      ownerId: 'user-alice-id',
      isPublic: true,
    ),
  );

  // Bob's document
  await repo.save(
    Document(
      id: UuidValue.fromString('00000000-0000-0000-0000-000000000003'),
      title: 'Bob\'s Document',
      content: 'This is Bob\'s private document',
      ownerId: 'user-bob-id',
      isPublic: false,
    ),
  );

  print('Seeded 3 test documents (2 for Alice, 1 for Bob)\n');
}

import 'dart:convert';

import 'package:shelf/shelf.dart';

/// Register the handler under InvalidEmailException in CrudResource.
/// The repository checks the rule. The HTTP layer decides how to report it.
Response handleInvalidEmailException(Object error) =>
    _problem(400, 'Bad Request', 'Provide a valid email address.');

/// A public signup flow may need a less specific response to keep account
/// membership private. These demo users are already listed publicly.
Response handleDuplicateEmailException(Object error) =>
    _problem(409, 'Conflict', 'Choose a different email address.');

Response _problem(int status, String title, String detail) => Response(
      status,
      headers: {'Content-Type': 'application/problem+json'},
      body: jsonEncode({
        'type': 'about:blank',
        'title': title,
        'status': status,
        'detail': detail,
      }),
    );

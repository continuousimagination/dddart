import 'package:dddart/dddart.dart';
import 'package:dddart_rest/dddart_rest.dart';
import '../models/user.dart';
import '../repositories/user_repository.dart';

/// An unfiltered page goes directly to the repository's list method.
Future<QueryResult<User>> userCollectionHandler(
  Repository<User, UuidValue> repository,
  Map<String, String> queryParams,
  int skip,
  int take,
  AuthorizedQuery<void> authorization,
) async {
  final page = await (repository as UserRepository).list(
    skip: skip,
    take: take,
  );
  return QueryResult(page.items, totalCount: page.totalCount);
}

/// A single firstName filter selects this handler. CrudResource passes skip
/// and take separately, then sends totalCount in the X-Total-Count header.
Future<QueryResult<User>> firstNameQueryHandler(
  Repository<User, UuidValue> repository,
  Map<String, String> queryParams,
  int skip,
  int take,
  AuthorizedQuery<void> authorization,
) async {
  // Extract the firstName parameter from the query string
  final firstName = queryParams['firstName'];

  // Validate the parameter - return empty result if missing or empty
  if (firstName == null || firstName.isEmpty) {
    return QueryResult<User>([], totalCount: 0);
  }

  final page = await (repository as UserRepository).findByFirstName(
    firstName,
    skip: skip,
    take: take,
  );

  // Return QueryResult with both the paginated items and total count
  // The total count is used for the X-Total-Count response header,
  // allowing clients to implement pagination UI (e.g., "Showing 1-10 of 25")
  return QueryResult<User>(
    page.items,
    totalCount: page.totalCount,
  );
}

/// Even a unique lookup returns a page. An email filter can match at most
/// one user because the repository checks uniqueness during save.
Future<QueryResult<User>> emailQueryHandler(
  Repository<User, UuidValue> repository,
  Map<String, String> queryParams,
  int skip,
  int take,
  AuthorizedQuery<void> authorization,
) async {
  // Extract the email parameter from the query string
  final email = queryParams['email'];

  // Validate the parameter
  if (email == null || email.isEmpty) {
    return QueryResult<User>([], totalCount: 0);
  }

  final page = await (repository as UserRepository).findByEmail(
    email,
    skip: skip,
    take: take,
  );

  // Return QueryResult
  // For unique fields, totalCount will typically be 0 (not found) or 1 (found)
  return QueryResult<User>(
    page.items,
    totalCount: page.totalCount,
  );
}

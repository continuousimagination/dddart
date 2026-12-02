import 'package:dddart/dddart.dart';
import 'package:test/test.dart';

import 'test_helpers.dart';
import 'test_models.dart';

void main() {
  late TestSqliteHelper helper;
  late TestUserSqliteRepository repository;

  setUp(() async {
    helper = createTestHelper();
    repository = TestUserSqliteRepository(helper.connect());
    await repository.createTables();
  });
  tearDown(() => helper.disconnect());

  test('ordinary inserts and updates persist the refreshed timestamp',
      () async {
    final original = _user();
    final insertStartedAt = DateTime.now();

    await repository.save(original);

    _expectSavedTimestamps(
      original,
      await repository.getById(original.id),
      insertStartedAt,
    );

    // A deliberately old timestamp proves the update refreshes it, without
    // relying on two successive writes having different clock readings.
    final modified = _user(id: original.id, name: 'Updated');
    final updateStartedAt = DateTime.now();

    await repository.save(modified);

    final stored = await repository.getById(original.id);
    expect(stored.name, 'Updated');
    _expectSavedTimestamps(modified, stored, updateStartedAt);
  });

  test(
      'conditional saves stamp storage while a stale write leaves it unchanged',
      () async {
    final original = _user();
    final insertStartedAt = DateTime.now();
    final initialRevision = await repository.saveConditional(
      original,
      expected: const ExpectedRevision.absent(),
    );
    final initial = await repository.getVersioned(original.id);
    expect(initial.revision, initialRevision);
    _expectSavedTimestamps(original, initial.aggregate, insertStartedAt);

    final modified = _user(id: original.id, name: 'Winning write');
    final updateStartedAt = DateTime.now();
    final winningRevision = await repository.saveConditional(
      modified,
      expected: ExpectedRevision.match(initialRevision),
    );
    final winning = await repository.getVersioned(original.id);
    expect(winning.revision, winningRevision);
    expect(winningRevision, isNot(initialRevision));
    _expectSavedTimestamps(modified, winning.aggregate, updateStartedAt);

    final stale = _user(id: original.id, name: 'Stale write');
    final staleTimestamp = stale.updatedAt;
    await expectLater(
      repository.saveConditional(
        stale,
        expected: ExpectedRevision.match(initialRevision),
      ),
      throwsA(isA<RevisionConflictException<UuidValue>>()),
    );

    final afterConflict = await repository.getVersioned(original.id);
    expect(afterConflict.revision, winningRevision);
    expect(afterConflict.aggregate.name, 'Winning write');
    expect(afterConflict.aggregate.updatedAt, winning.aggregate.updatedAt);
    expect(afterConflict.aggregate.createdAt, winning.aggregate.createdAt);
    expect(stale.updatedAt, staleTimestamp);
  });

  test('owned entities share the saved timestamp and restore it on rollback',
      () async {
    final issues = NativeIssueSqliteRepositoryImpl(
      helper.connection,
      identityCodecs: identityCodecs(),
    );
    await issues.createTables();
    final original = _issue('Original');
    final insertStartedAt = DateTime.now();

    await issues.save(original);

    final initial = await issues.getVersioned(original.id);
    _expectSavedGraphTimestamps(original, initial.aggregate, insertStartedAt);

    final modified = _issue('Updated');
    final updateStartedAt = DateTime.now();
    final revision = await issues.saveConditional(
      modified,
      expected: ExpectedRevision.match(initial.revision),
    );
    final winning = await issues.getVersioned(original.id);
    expect(winning.revision, revision);
    _expectSavedGraphTimestamps(modified, winning.aggregate, updateStartedAt);

    await helper.connection.execute(
      "CREATE TRIGGER fail_child BEFORE INSERT ON fixture_native_issues_comments WHEN NEW.message = 'fail' BEGIN SELECT RAISE(ABORT, 'injected child failure'); END",
    );
    final rejected = _issue('fail');
    final rootTimestamp = rejected.updatedAt;
    final childTimestamp = rejected.comments.single.updatedAt;

    await expectLater(
      issues.saveConditional(
        rejected,
        expected: ExpectedRevision.match(revision),
      ),
      throwsA(isA<RepositoryException>()),
    );

    expect(rejected.updatedAt, rootTimestamp);
    expect(rejected.comments.single.updatedAt, childTimestamp);
    final afterFailure = await issues.getVersioned(original.id);
    expect(afterFailure.revision, revision);
    expect(afterFailure.aggregate.label, 'Updated');
    expect(afterFailure.aggregate.comments.single.message, 'Updated');
    expect(afterFailure.aggregate.updatedAt, winning.aggregate.updatedAt);
    expect(afterFailure.aggregate.createdAt, winning.aggregate.createdAt);
    expect(
      afterFailure.aggregate.comments.single.updatedAt,
      winning.aggregate.comments.single.updatedAt,
    );
    expect(
      afterFailure.aggregate.comments.single.createdAt,
      winning.aggregate.comments.single.createdAt,
    );
  });
}

NativeIssue _issue(String label) => NativeIssue(
      id: const NativeId('timestamp-issue'),
      label: label,
      reference: const NativeId('reference'),
      createdAt: DateTime.utc(2000),
      updatedAt: DateTime.utc(2001),
      comments: [
        NativeComment(
          id: const ScopedId('timestamp-issue', 1),
          authorId: const NativeId('author'),
          message: label,
          createdAt: DateTime.utc(2002),
          updatedAt: DateTime.utc(2003),
        ),
      ],
    );

void _expectSavedGraphTimestamps(
  NativeIssue submitted,
  NativeIssue stored,
  DateTime startedAt,
) {
  expect(submitted.createdAt, DateTime.utc(2000));
  expect(submitted.comments.single.createdAt, DateTime.utc(2002));
  expect(stored.createdAt, submitted.createdAt);
  expect(stored.comments.single.createdAt, submitted.comments.single.createdAt);
  expect(submitted.comments.single.updatedAt, submitted.updatedAt);
  expect(stored.comments.single.updatedAt, stored.updatedAt);
  expect(
    stored.updatedAt.microsecondsSinceEpoch,
    submitted.updatedAt.microsecondsSinceEpoch,
  );
  expect(
    stored.updatedAt.microsecondsSinceEpoch,
    inInclusiveRange(
      startedAt.microsecondsSinceEpoch,
      DateTime.now().microsecondsSinceEpoch,
    ),
  );
}

TestUser _user({UuidValue? id, String name = 'Original'}) => TestUser(
      id: id,
      name: name,
      email: 'test@example.com',
      isActive: true,
      createdAt: DateTime.utc(2000),
      updatedAt: DateTime.utc(2001),
    );

void _expectSavedTimestamps(
  TestUser submitted,
  TestUser stored,
  DateTime startedAt,
) {
  expect(submitted.createdAt, DateTime.utc(2000));
  expect(stored.createdAt, submitted.createdAt);
  // Compare instants because the SQLite adapter normalizes stored dates to UTC.
  expect(
    stored.updatedAt.microsecondsSinceEpoch,
    submitted.updatedAt.microsecondsSinceEpoch,
  );
  expect(
    stored.updatedAt.microsecondsSinceEpoch,
    inInclusiveRange(
      startedAt.microsecondsSinceEpoch,
      DateTime.now().microsecondsSinceEpoch,
    ),
  );
}

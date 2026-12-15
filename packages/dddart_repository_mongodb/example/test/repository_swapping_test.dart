import 'package:dddart/dddart.dart';
import 'package:dddart_repository_mongodb_example/domain/user_with_custom_repo.dart';
import 'package:test/test.dart';

void main() {
  test('the user creation workflow runs without MongoDB', () async {
    final Repository<UserWithCustomRepo, UuidValue> users =
        InMemoryRepository<UserWithCustomRepo, UuidValue>();
    final user = UserWithCustomRepo(
      firstName: 'Test',
      lastName: 'User',
      email: 'test@example.com',
      createdAt: DateTime.utc(2020),
      updatedAt: DateTime.utc(2020),
    );

    await users.save(user);
    final retrieved = await users.getById(user.id);
    expect(retrieved.fullName, 'Test User');
    expect(retrieved.email, 'test@example.com');
    expect(retrieved.createdAt, DateTime.utc(2020));
    expect(retrieved.updatedAt.isAfter(retrieved.createdAt), isTrue);
  });
}

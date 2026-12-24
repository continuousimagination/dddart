import 'dart:io';

import 'package:test/test.dart';

void main() {
  test(
    'a clean consumer analyzes generated code and compiles custom reads',
    () async {
      final packageRoot = _findPackageRoot();
      final packagesRoot = packageRoot.parent;
      final fixture = Directory.systemTemp.createTempSync(
        'dddart_repository_mongodb_clean_consumer_',
      );
      addTearDown(() => fixture.deleteSync(recursive: true));

      // Include generated parts, which the repository's own analysis excludes.
      File('${fixture.path}/analysis_options.yaml').writeAsStringSync('''
linter:
  rules:
    - curly_braces_in_flow_control_structures
''');

      File('${fixture.path}/pubspec.yaml').writeAsStringSync('''
name: dddart_repository_mongodb_clean_consumer
publish_to: none

environment:
  sdk: '>=3.5.0 <4.0.0'

dependencies:
  dddart: any
  dddart_json: any
  dddart_repository_mongodb:
    path: ${packageRoot.path}
  dddart_serialization: any
  mongo_dart: any

dev_dependencies:
  build_runner: ^2.4.0

dependency_overrides:
  dddart:
    path: ${packagesRoot.path}/dddart
  dddart_json:
    path: ${packagesRoot.path}/dddart_json
  dddart_serialization:
    path: ${packagesRoot.path}/dddart_serialization
''');

      final libDirectory = Directory('${fixture.path}/lib')..createSync();
      File('${libDirectory.path}/model.dart').writeAsStringSync(
        '''
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_repository_mongodb/dddart_repository_mongodb.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:dddart_serialization/dddart_serialization.dart';

__GENERATED_PART_DIRECTIVE__

class NativeIdentity extends Identity {
  const NativeIdentity(this.value);
  final String value;
  @override List<Object?> get props => [value];
}

class NativeIdentityCodec implements IdentityCodec<NativeIdentity> {
  @override String toJson(NativeIdentity id) => id.value;
  @override NativeIdentity fromJson(Object? value) => NativeIdentity(value as String);
  @override String toKey(NativeIdentity id) => id.value;
  @override NativeIdentity fromKey(String key) => NativeIdentity(key);
}

abstract interface class BroadConsumerReads {
  Future<Iterable<ConsumerAggregate>> getAll();
}

abstract interface class ConsumerRepository
    implements Repository<ConsumerAggregate, NativeIdentity>,
        ConditionalAggregateRepository<ConsumerAggregate, NativeIdentity>,
        BroadConsumerReads {
  @override
  Future<List<ConsumerAggregate>> getAll();

  Future<List<ConsumerAggregate>> scanPage({required int limit});

  Future<ConsumerAggregate?> findBySlug(String slug);
}

@Serializable()
@GenerateMongoRepository(
  collectionName: 'consumer_aggregates',
  implements: ConsumerRepository,
)
class ConsumerAggregate extends AggregateRoot<NativeIdentity> {
  ConsumerAggregate({
    required this.slug,
    required super.id,
    super.createdAt,
    super.updatedAt,
  });

  final String slug;
}

class ConsumerAggregateRepository
    extends ConsumerAggregateMongoRepositoryBase {
  ConsumerAggregateRepository(super.database, {super.identityCodecs});

  @override
  Future<List<ConsumerAggregate>> getAll() =>
      Future.value(<ConsumerAggregate>[]);

  @override
  Future<List<ConsumerAggregate>> scanPage({required int limit}) =>
      Future.value(<ConsumerAggregate>[]);

  @override
  Future<ConsumerAggregate?> findBySlug(String slug) => Future.value();
}
'''
            .replaceFirst(
          '__GENERATED_PART_DIRECTIVE__',
          "part 'model.g.dart';",
        ),
      );

      final binDirectory = Directory('${fixture.path}/bin')..createSync();
      File('${binDirectory.path}/main.dart').writeAsStringSync('''
import 'package:mongo_dart/mongo_dart.dart';
import 'package:dddart_repository_mongodb_clean_consumer/model.dart';
import 'package:dddart_serialization/dddart_serialization.dart';

ConsumerRepository createRepository(Db connection) =>
    ConsumerAggregateRepository(connection);

void main() {
  final connection = Db('mongodb://127.0.0.1:1/not_open');
  createRepository(connection);
  final codecs = IdentityCodecRegistry()..register<NativeIdentity>('native',NativeIdentityCodec());
  final repository = ConsumerAggregateRepository(connection, identityCodecs:codecs);
  Future<ConsumerAggregate> Function(NativeIdentity) lookup = repository.getById;
  Future<void> Function(NativeIdentity) delete = repository.deleteById;
  final serializer = ConsumerAggregateJsonSerializer.withIdentityCodecs(codecs);
  final original = ConsumerAggregate(id:const NativeIdentity('native/%, café'),slug:'issue');
  if(serializer.deserialize(serializer.serialize(original)).id!=original.id || lookup == delete) throw StateError('Typed identity failed');
  // The fixture never opens a database connection.
}
''');

      await _expectDartSuccess(fixture, ['pub', 'get', '--offline']);
      await _expectDartSuccess(
        fixture,
        [
          'run',
          'build_runner',
          'build',
          '--delete-conflicting-outputs',
        ],
      );

      final generatedFile = File('${libDirectory.path}/model.g.dart');
      expect(generatedFile.existsSync(), isTrue);
      final generated = generatedFile.readAsStringSync();
      expect(
        _occurrenceCount(
          generated,
          'Future<List<ConsumerAggregate>> getAll();',
        ),
        1,
      );
      expect(
        generated,
        isNot(contains('Future<Iterable<ConsumerAggregate>> getAll();')),
      );
      expect(
        _occurrenceCount(
          generated,
          'Future<List<ConsumerAggregate>> scanPage({required int limit});',
        ),
        1,
      );
      expect(
        _occurrenceCount(
          generated,
          'Future<ConsumerAggregate?> findBySlug(String slug);',
        ),
        1,
      );
      expect(generated, isNot(contains('_collection.find(')));

      await _expectDartSuccess(fixture, ['analyze', '--fatal-infos']);
      Directory('${fixture.path}/build').createSync();
      await _expectDartSuccess(
        fixture,
        [
          'compile',
          'kernel',
          'bin/main.dart',
          '-o',
          'build/main.dill',
        ],
      );
      await _expectDartSuccess(fixture, ['run', 'bin/main.dart']);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

Directory _findPackageRoot() {
  var current = Directory.current.absolute;
  while (current.parent.path != current.path) {
    final pubspec = File('${current.path}/pubspec.yaml');
    if (pubspec.existsSync() &&
        pubspec
            .readAsStringSync()
            .contains('name: dddart_repository_mongodb\n')) {
      return current;
    }
    current = current.parent;
  }
  throw StateError(
    'Could not locate the dddart_repository_mongodb package root.',
  );
}

int _occurrenceCount(String source, String value) =>
    source.split(value).length - 1;

Future<void> _expectDartSuccess(
  Directory workingDirectory,
  List<String> arguments,
) async {
  final result = await Process.run(
    Platform.resolvedExecutable,
    arguments,
    workingDirectory: workingDirectory.path,
    environment: {
      ...Platform.environment,
      'CI': 'true',
    },
  );

  expect(
    result.exitCode,
    0,
    reason: [
      'dart ${arguments.join(' ')} failed in ${workingDirectory.path}',
      result.stdout,
      result.stderr,
    ].join('\n'),
  );
}

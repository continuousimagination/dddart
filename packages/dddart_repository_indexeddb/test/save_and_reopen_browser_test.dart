@TestOn('browser')
library;

import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_repository_indexeddb/dddart_repository_indexeddb.dart';
import 'package:idb_shim/idb_client_native.dart';
import 'package:test/test.dart';

class Note extends AggregateRoot<UuidValue> {
  Note({required this.text, UuidValue? id, super.createdAt, super.updatedAt})
      : super(id: id ?? UuidValue.generate());

  final String text;
}

// The snapshot includes everything required to restore the saved note.
String encodeNote(Note note) => jsonEncode({
      'id': note.id.uuid,
      'text': note.text,
      'createdAt': note.createdAt.toUtc().toIso8601String(),
      'updatedAt': note.updatedAt.toUtc().toIso8601String(),
    });

Note decodeNote(String payload) {
  final fields = jsonDecode(payload) as Map<String, dynamic>;
  return Note(
    id: UuidValue.fromString(fields['id'] as String),
    text: fields['text'] as String,
    createdAt: DateTime.parse(fields['createdAt'] as String),
    updatedAt: DateTime.parse(fields['updatedAt'] as String),
  );
}

void main() {
  test('a note survives closing and reopening IndexedDB', () async {
    // Use a dedicated database so cleanup never touches other notes.
    final databaseName = 'dddart-notes-${UuidValue.generate()}';
    final factory = idbFactoryNative;
    IndexedDbRepository<Note, UuidValue> openNotes() =>
        IndexedDbRepository<Note, UuidValue>(
          factory: factory,
          databaseName: databaseName,
          storeName: 'notes',
          encode: encodeNote,
          decode: decodeNote,
        );

    final note = Note(text: 'hello');
    try {
      final writer = openNotes();
      try {
        await writer.save(note);
      } finally {
        await writer.close();
      }

      final reader = openNotes();
      try {
        final saved = await reader.getById(note.id);
        expect(saved, isNot(same(note)));
        expect(saved.id, note.id);
        expect(saved.text, 'hello');
        expect(saved.createdAt, note.createdAt.toUtc());
        expect(saved.updatedAt, note.updatedAt.toUtc());
      } finally {
        await reader.close();
      }
    } finally {
      await factory.deleteDatabase(databaseName);
    }
  });
}

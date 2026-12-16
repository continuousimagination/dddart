# Save a note in the browser with IndexedDB

Write a note, refresh the page, and load it again from the browser's own
database. The app runs entirely in the browser. The local server only serves
the app files. No database server, code generator or account is required.

## Set up the application

Run `dart --version` and `git --version`. Check the SDK range in the
[manifest](pubspec.yaml.txt). Pub needs network access to GitHub and the
package registry. Use Chrome with site storage enabled and a local web
server. The commands below use Python 3 and a free port 8080.

Create an empty directory outside this repository. If you have the complete
app, skip to [Compile and serve](#compile-and-serve).

```sh
mkdir dddart_indexeddb_quickstart
cd dddart_indexeddb_quickstart
mkdir web
```

Copy the [example pubspec](pubspec.yaml.txt) into the application as
`pubspec.yaml`.

## Build the page

Save this as `web/index.html`. The script runs after the controls are ready.

<!-- dddart-source: docs/quickstarts/indexeddb/web/index.html -->
```html
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>My note · DDDart IndexedDB</title>
  <style>
    body { font: 1.1rem/1.5 system-ui; color: #183137; background: #f3f6f1; }
    main { max-width: 32rem; margin: 10vh auto; padding: 1.5rem; }
    textarea { box-sizing: border-box; width: 100%; padding: 1rem; font: inherit; }
    button { font: inherit; padding: .5rem 1rem; margin-top: .5rem; }
    #save { color: white; background: #126355; border: 2px solid #126355; }
    button:disabled { opacity: .6; }
  </style>
  <script defer src="main.dart.js"></script>
</head>
<body>
  <main>
    <h1>My note</h1>
    <p>Save a note, then refresh to read it from IndexedDB.</p>
    <label for="note">Note text</label>
    <textarea id="note" rows="4" disabled></textarea>
    <button id="save" disabled>Save note</button>
    <button id="delete" disabled>Delete note</button>
    <p id="status" role="status">Opening IndexedDB…</p>
  </main>
</body>
</html>
```
<!-- /dddart-source -->

## Save and restore a snapshot

Save this as `web/main.dart`. One fixed ID gives the demo a single note to look
up on each visit. The encoder records the ID, text and both timestamps. The
decoder constructs a new object with those values. Only a missing record
means the reader can start a new note.

<!-- dddart-source: docs/quickstarts/indexeddb/web/main.dart -->
```dart
import 'dart:convert';
import 'dart:js_interop';

import 'package:dddart/dddart.dart';
import 'package:dddart_repository_indexeddb/dddart_repository_indexeddb.dart';
import 'package:idb_shim/idb_client_native.dart';
import 'package:web/web.dart' as web;

class Note extends AggregateRoot<UuidValue> {
  Note({required super.id, required this.text, super.createdAt, super.updatedAt});

  final String text;
}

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

Future<void> main() async {
  final id = UuidValue.fromString('57bb4ab5-5f33-40a4-b68c-3662c21d616a');
  final field = web.document.querySelector('#note') as web.HTMLTextAreaElement;
  final save = web.document.querySelector('#save') as web.HTMLButtonElement;
  final remove = web.document.querySelector('#delete') as web.HTMLButtonElement;
  final status = web.document.querySelector('#status')!;
  Note? current;

  // Serialize actions in this tab and close each connection after use.
  Future<void> run(Future<String> Function(Repository<Note, UuidValue>) action) async {
    field.disabled = save.disabled = remove.disabled = true;
    final notes = IndexedDbRepository<Note, UuidValue>(
      factory: idbFactoryNative,
      databaseName: 'dddart-indexeddb-quickstart',
      storeName: 'notes',
      encode: encodeNote,
      decode: decodeNote,
    );
    try {
      final message = await action(notes);
      field.disabled = save.disabled = false;
      remove.disabled = current == null;
      status.textContent = message;
    } catch (_) {
      status.textContent = 'Check browser storage and refresh before retrying.';
    } finally {
      await notes.close();
    }
  }

  save.onclick = ((web.Event _) {
    run((notes) async {
      final edited = Note(
        id: id,
        text: field.value,
        createdAt: current?.createdAt,
        updatedAt: current?.updatedAt,
      );
      await notes.save(edited);
      current = edited;
      return 'Saved. Refresh this page.';
    });
  }).toJS;

  remove.onclick = ((web.Event _) {
    run((notes) async {
      await notes.deleteById(id);
      current = null;
      field.value = '';
      return 'No saved note.';
    });
  }).toJS;

  await run((notes) async {
    try {
      final restored = await notes.getById(id);
      current = restored;
      field.value = restored.text;
      return 'Restored from IndexedDB.';
    } on RepositoryException catch (error) {
      if (error.type != RepositoryExceptionType.notFound) rethrow;
      field.value = '';
      return 'No saved note.';
    }
  });
}
```
<!-- /dddart-source -->

## Compile and serve

From the directory containing `pubspec.yaml`, fetch dependencies and compile
the browser app. Repeat the compile command after editing Dart code.

<!-- dddart-source: docs/quickstarts/indexeddb/commands.sh -->
```sh
dart pub get
dart compile js web/main.dart -o web/main.dart.js
```
<!-- /dddart-source -->

Start the server in the same terminal.

```sh
python3 -m http.server 8080 --bind 127.0.0.1 --directory web
```

Open `http://127.0.0.1:8080/` in Chrome. Use that exact URL each time.
Changing the scheme, host or port changes which browser database you reach.

## Check the result and clean up

1. On a first visit, expect **No saved note.** Type `Ship the first version`
   and click **Save note**. Wait for **Saved. Refresh this page.**
2. Refresh the page. Check for **Restored from IndexedDB.** and the same text.
   Change the text and refresh without saving. The last saved text returns.
3. Click **Delete note** and refresh. Expect **No saved note.** again.
   Stop the local server with Ctrl+C.

Stopping the server leaves browser storage intact. **Delete note** removes the
demo record and leaves its empty database. This single-tab demo uses ordinary
saves, so another tab can overwrite your changes. See the
[IndexedDB guide](../../../packages/dddart_repository_indexeddb/README.md)
for conditional writes, quotas and cross-tab behavior.

import 'dart:io';

/// Where the app keeps its two files (data and screen settings).
abstract class Storage {
  Future<String?> read(String name);
  Future<void> write(String name, String text);
}

/// Files in the app's private folder on the phone.
class FileStorage implements Storage {
  FileStorage(this.dir);

  final Directory dir;

  @override
  Future<String?> read(String name) async {
    final f = File('${dir.path}/$name');
    if (!await f.exists()) return null;
    return f.readAsString();
  }

  /// Writes a new file next to the old one, then swaps it in, so a crash can't leave half a file.
  @override
  Future<void> write(String name, String text) async {
    await dir.create(recursive: true);
    final tmp = File('${dir.path}/$name.tmp');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename('${dir.path}/$name');
  }
}

/// Keeps files in memory: for tests, and when the phone's folder can't be used.
class MemoryStorage implements Storage {
  MemoryStorage([Map<String, String>? files]) : files = files ?? {};

  final Map<String, String> files;

  @override
  Future<String?> read(String name) async => files[name];

  @override
  Future<void> write(String name, String text) async {
    files[name] = text;
  }
}

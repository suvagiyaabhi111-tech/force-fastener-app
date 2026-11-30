import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// A file the app hands to the phone: a price list or a backup.
class OutFile {
  const OutFile(this.name, this.mime, this.bytes);

  /// A text file, like a backup.
  factory OutFile.text(String name, String mime, String text) => OutFile(name, mime, Uint8List.fromList(utf8.encode(text)));

  final String name;
  final String mime;
  final Uint8List bytes;
}

enum SaveResult { downloads, picked, cancelled }

/// What the app asks of the phone. On Android this goes to MainActivity.kt; tests use a fake.
abstract class Device {
  /// Opens the share sheet (WhatsApp, Drive, Gmail…) with the files.
  Future<void> share(List<OutFile> files);

  /// Saves a file to the phone's Downloads folder (or where the person picks, on old phones).
  Future<SaveResult> save(OutFile file);

  /// Lets the person pick a file; its bytes, or null when they cancel.
  Future<Uint8List?> pickFile();

  /// Opens a link, like wa.me for WhatsApp. False when nothing on the phone can open it.
  Future<bool> openUrl(String url);

  Future<void> copyText(String text);
}

/// Folders of the app on the phone.
class AppDirs {
  const AppDirs({required this.files, required this.cache});

  /// Private files that stay until the app is uninstalled.
  final String files;

  /// Temporary files; files to share are written here first.
  final String cache;
}

class PhoneDevice implements Device {
  PhoneDevice(this.dirs);

  static const channel = MethodChannel('force_fastener/device');

  final AppDirs dirs;

  /// Asks Android for the app's folders; null when not running on the phone.
  static Future<AppDirs?> loadDirs() async {
    try {
      final m = await channel.invokeMapMethod<String, String>('dirs');
      final files = m?['files'];
      final cache = m?['cache'];
      if (files == null || cache == null) return null;
      return AppDirs(files: files, cache: cache);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Writes the files to a fresh folder under cache/share, and clears out folders from earlier shares.
  Future<List<String>> _write(List<OutFile> files) async {
    final root = Directory('${dirs.cache}/share');
    final now = DateTime.now().millisecondsSinceEpoch;
    if (await root.exists()) {
      await for (final e in root.list()) {
        final made = int.tryParse(e.path.split('/').last);
        if (made == null || now - made > 10 * 60 * 1000) {
          try {
            await e.delete(recursive: true);
          } catch (_) {
            // Still in use by another app; it goes next time.
          }
        }
      }
    }
    final dir = Directory('${root.path}/$now');
    await dir.create(recursive: true);
    final paths = <String>[];
    for (final f in files) {
      final file = File('${dir.path}/${f.name}');
      await file.writeAsBytes(f.bytes, flush: true);
      paths.add(file.path);
    }
    return paths;
  }

  @override
  Future<void> share(List<OutFile> files) async {
    final paths = await _write(files);
    final mimes = files.map((f) => f.mime).toSet();
    await channel.invokeMethod<bool>('shareFiles', {'paths': paths, 'mime': mimes.length == 1 ? mimes.first : '*/*'});
  }

  @override
  Future<SaveResult> save(OutFile file) async {
    final paths = await _write([file]);
    final r = await channel.invokeMethod<String>('saveFile', {'path': paths.first, 'name': file.name, 'mime': file.mime});
    if (r == 'downloads') return SaveResult.downloads;
    if (r == 'picked') return SaveResult.picked;
    return SaveResult.cancelled;
  }

  @override
  Future<Uint8List?> pickFile() => channel.invokeMethod<Uint8List>('pickFile');

  @override
  Future<bool> openUrl(String url) async => await channel.invokeMethod<bool>('openUrl', {'url': url}) ?? false;

  @override
  Future<void> copyText(String text) => Clipboard.setData(ClipboardData(text: text));
}

/// Used when the app runs somewhere other than the phone (a computer, for trying it out).
class FallbackDevice implements Device {
  const FallbackDevice();

  @override
  Future<void> share(List<OutFile> files) => Future.error(UnsupportedError('share'));

  @override
  Future<SaveResult> save(OutFile file) => Future.error(UnsupportedError('save'));

  @override
  Future<Uint8List?> pickFile() async => null;

  @override
  Future<bool> openUrl(String url) async => false;

  @override
  Future<void> copyText(String text) => Clipboard.setData(ClipboardData(text: text));
}

import 'package:flutter/services.dart';
import 'package:force_fastener/platform/device.dart';

/// A phone for tests: remembers what the app asked for.
class FakeDevice implements Device {
  final shared = <List<OutFile>>[];
  final saved = <OutFile>[];
  final urls = <String>[];
  final copied = <String>[];

  /// What [pickFile] hands back next.
  List<int>? nextPick;
  SaveResult saveResult = SaveResult.downloads;

  @override
  Future<void> share(List<OutFile> files) async => shared.add(files);

  @override
  Future<SaveResult> save(OutFile file) async {
    saved.add(file);
    return saveResult;
  }

  @override
  Future<Uint8List?> pickFile() async => nextPick == null ? null : Uint8List.fromList(nextPick!);

  @override
  Future<bool> openUrl(String url) async {
    urls.add(url);
    return true;
  }

  @override
  Future<void> copyText(String text) async => copied.add(text);
}

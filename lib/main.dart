import 'dart:io';

import 'package:flutter/material.dart';

import 'app.dart';
import 'data/storage.dart';
import 'data/store.dart';
import 'platform/device.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dirs = await PhoneDevice.loadDirs();
  final Storage storage = dirs == null ? MemoryStorage() : FileStorage(Directory(dirs.files));
  final store = await AppStore.load(storage);
  final Device device = dirs == null ? const FallbackDevice() : PhoneDevice(dirs);
  runApp(ForceFastenerApp(store: store, device: device));
}

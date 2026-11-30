import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../platform/device.dart';
import 'layout.dart';
import 'painter.dart';
import 'pdf.dart';

ui.Image? _mark;

/// The screw mark for the top of price lists, loaded once.
Future<ui.Image?> loadMark() async {
  if (_mark != null) return _mark;
  try {
    final data = await rootBundle.load('assets/images/mark.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    final frame = await codec.getNextFrame();
    _mark = frame.image;
  } catch (_) {
    _mark = null;
  }
  return _mark;
}

/// Draws every page at full size (1654 × 2339).
Future<List<ui.Image>> renderPages(PriceListDoc doc) async {
  final out = <ui.Image>[];
  for (var i = 0; i < doc.pages.length; i++) {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    doc.paintPage(canvas, i);
    final picture = recorder.endRecording();
    out.add(await picture.toImage(pageW.round(), pageH.round()));
    picture.dispose();
  }
  return out;
}

/// The price list as files: one PDF, or one PNG picture per page.
Future<List<OutFile>> exportPriceList(PriceListDoc doc, {required bool pdf, required String baseName}) async {
  final images = await renderPages(doc);
  try {
    if (pdf) {
      final pictures = <PdfPicture>[];
      for (final img in images) {
        final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (data == null) throw StateError('page not drawn');
        pictures.add(PdfPicture(img.width, img.height, rgbaToRgb(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes))));
      }
      return [OutFile('$baseName.pdf', 'application/pdf', buildPdf(pictures, title: baseName))];
    }
    final files = <OutFile>[];
    for (var i = 0; i < images.length; i++) {
      final data = await images[i].toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('page not drawn');
      final name = images.length > 1 ? '$baseName-${i + 1}.png' : '$baseName.png';
      files.add(OutFile(name, 'image/png', data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)));
    }
    return files;
  } finally {
    for (final img in images) {
      img.dispose();
    }
  }
}

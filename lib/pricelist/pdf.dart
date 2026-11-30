// A small PDF writer: one full-page picture per A4 page. The pictures are the drawn
// price list pages, so Gujarati text looks exactly as on screen.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// A page picture as plain RGB bytes, 3 per pixel, row by row.
class PdfPicture {
  const PdfPicture(this.width, this.height, this.rgb);

  final int width;
  final int height;
  final Uint8List rgb;
}

/// RGBA bytes (from a drawn page) to RGB. The pages are opaque, so alpha is dropped.
Uint8List rgbaToRgb(List<int> rgba) {
  final n = rgba.length ~/ 4;
  final out = Uint8List(n * 3);
  var j = 0;
  for (var i = 0; i < n * 4; i += 4) {
    out[j] = rgba[i];
    out[j + 1] = rgba[i + 1];
    out[j + 2] = rgba[i + 2];
    j += 3;
  }
  return out;
}

/// Builds the PDF file. Each picture fills one A4 page.
Uint8List buildPdf(List<PdfPicture> pages, {String title = ''}) {
  const pw = '595.28';
  const ph = '841.89';
  final b = BytesBuilder(copy: false);
  final offsets = <int, int>{};
  void put(String s) => b.add(latin1.encode(s));
  void obj(int id, String body) {
    offsets[id] = b.length;
    put('$id 0 obj\n$body\nendobj\n');
  }

  put('%PDF-1.4\n');
  b.add(const [0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);
  final n = pages.length;
  obj(1, '<< /Type /Catalog /Pages 2 0 R >>');
  final kids = [for (var i = 0; i < n; i++) '${4 + 3 * i} 0 R'].join(' ');
  obj(2, '<< /Type /Pages /Count $n /Kids [$kids] >>');
  final ascii = title.replaceAll(RegExp(r'[^\x20-\x7E]'), '').replaceAll(RegExp(r'[()\\]'), '');
  obj(3, '<< /Producer (Force Fastener Rate Book) /Title ($ascii) >>');
  for (var i = 0; i < n; i++) {
    final pageId = 4 + 3 * i;
    final contentId = 5 + 3 * i;
    final imageId = 6 + 3 * i;
    final pg = pages[i];
    obj(
      pageId,
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $pw $ph] /Resources << /XObject << /Im$i $imageId 0 R >> >> /Contents $contentId 0 R >>',
    );
    final content = 'q $pw 0 0 $ph 0 0 cm /Im$i Do Q';
    obj(contentId, '<< /Length ${content.length} >>\nstream\n$content\nendstream');
    final data = zlib.encode(pg.rgb);
    offsets[imageId] = b.length;
    put(
      '$imageId 0 obj\n<< /Type /XObject /Subtype /Image /Width ${pg.width} /Height ${pg.height} '
      '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /Length ${data.length} >>\nstream\n',
    );
    b.add(data);
    put('\nendstream\nendobj\n');
  }
  final last = 3 + 3 * n;
  final xrefAt = b.length;
  final xref = StringBuffer('xref\n0 ${last + 1}\n0000000000 65535 f \n');
  for (var id = 1; id <= last; id++) {
    xref.write('${offsets[id]!.toString().padLeft(10, '0')} 00000 n \n');
  }
  put(xref.toString());
  put('trailer\n<< /Size ${last + 1} /Root 1 0 R /Info 3 0 R >>\nstartxref\n$xrefAt\n%%EOF\n');
  return b.takeBytes();
}

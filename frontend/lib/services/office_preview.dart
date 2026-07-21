import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:xml/xml.dart';

class PptxSlidePreview {
  const PptxSlidePreview(this.index, this.text);

  final int index;
  final String text;
}

String extractDocxText(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final xmlFile = archive.files
      .whereType<ArchiveFile?>()
      .cast<ArchiveFile?>()
      .firstWhere(
        (f) => f != null && f.name == 'word/document.xml',
        orElse: () => null,
      );
  if (xmlFile == null) {
    return '';
  }
  final raw = xmlFile.content as List<int>;
  final doc = XmlDocument.parse(utf8.decode(raw));

  final paragraphs = <String>[];
  for (final p in doc.descendants.whereType<XmlElement>()) {
    if (p.name.local != 'p') continue;
    final texts = <String>[];
    for (final t in p.descendants.whereType<XmlElement>()) {
      if (t.name.local == 't') {
        final v = t.innerText;
        if (v.isNotEmpty) texts.add(v);
      }
      if (t.name.local == 'tab') {
        texts.add('\t');
      }
      if (t.name.local == 'br') {
        texts.add('\n');
      }
    }
    final line = texts.join();
    if (line.trim().isNotEmpty) {
      paragraphs.add(line.trimRight());
    }
  }

  return paragraphs.join('\n\n');
}

Map<String, List<List<String>>> extractXlsxTables(
  Uint8List bytes, {
  int maxRows = 200,
  int maxCols = 40,
}) {
  final excel = Excel.decodeBytes(bytes);
  final result = <String, List<List<String>>>{};

  for (final name in excel.tables.keys) {
    final table = excel.tables[name];
    if (table == null) continue;
    final rows = <List<String>>[];
    final limitRows = table.rows.length < maxRows ? table.rows.length : maxRows;
    var colCount = 0;
    for (var i = 0; i < limitRows; i++) {
      final len = table.rows[i].length;
      if (len > colCount) colCount = len;
    }
    final limitCols = colCount < maxCols ? colCount : maxCols;

    for (var r = 0; r < limitRows; r++) {
      final row = <String>[];
      for (var c = 0; c < limitCols; c++) {
        final cell = table.cell(
          CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r),
        );
        final v = cell.value;
        row.add(v == null ? '' : v.toString());
      }
      rows.add(row);
    }

    result[name] = rows;
  }

  return result;
}

List<PptxSlidePreview> extractPptxSlidesText(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final slideFiles =
      archive.files
          .where(
            (f) =>
                f.name.startsWith('ppt/slides/slide') &&
                f.name.endsWith('.xml'),
          )
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));

  final slides = <PptxSlidePreview>[];
  for (var i = 0; i < slideFiles.length; i++) {
    final raw = slideFiles[i].content as List<int>;
    final doc = XmlDocument.parse(utf8.decode(raw));

    final texts = <String>[];
    for (final el in doc.descendants.whereType<XmlElement>()) {
      if (el.name.local == 't') {
        final v = el.innerText.trim();
        if (v.isNotEmpty) texts.add(v);
      }
    }
    final joined = texts.join(' ');
    slides.add(PptxSlidePreview(i + 1, joined));
  }
  return slides;
}

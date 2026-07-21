import 'dart:typed_data';

import 'file_saver_io.dart' if (dart.library.html) 'file_saver_web.dart' as impl;

class FileSaver {
  static Future<void> saveAndOpen(Uint8List bytes, String fileName) async {
    await impl.saveAndOpen(bytes, fileName);
  }
}

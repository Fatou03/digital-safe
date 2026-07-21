import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../services/file_saver.dart';
import '../services/office_preview.dart';
import '../widgets/confidential_watermark.dart';

enum ViewableDocumentKind { pdf, image, docx, xlsx, pptx, unsupported }

ViewableDocumentKind viewableKindFor(String fileName, String? mime) {
  final n = fileName.toLowerCase();
  final m = mime?.toLowerCase() ?? '';
  if (m.contains('pdf') || n.endsWith('.pdf')) {
    return ViewableDocumentKind.pdf;
  }
  if (m.startsWith('image/') ||
      n.endsWith('.png') ||
      n.endsWith('.jpg') ||
      n.endsWith('.jpeg') ||
      n.endsWith('.gif') ||
      n.endsWith('.webp') ||
      n.endsWith('.bmp')) {
    return ViewableDocumentKind.image;
  }
  if (m.contains('wordprocessingml') || n.endsWith('.docx')) {
    return ViewableDocumentKind.docx;
  }
  if (m.contains('spreadsheetml') || n.endsWith('.xlsx')) {
    return ViewableDocumentKind.xlsx;
  }
  if (m.contains('presentationml') || n.endsWith('.pptx')) {
    return ViewableDocumentKind.pptx;
  }
  return ViewableDocumentKind.unsupported;
}

/// Visionneur intégré (PDF / images) avec filigrane ; export explicite selon [allowExportToDevice].
class SecureDocumentViewerScreen extends StatefulWidget {
  const SecureDocumentViewerScreen({
    super.key,
    required this.bytes,
    required this.fileName,
    this.mimeType,
    required this.watermarkLabel,
    this.userEmail,
    this.organisationName,
    required this.allowExportToDevice,
  });

  final Uint8List bytes;
  final String fileName;
  final String? mimeType;
  final String watermarkLabel;
  final String? userEmail;
  final String? organisationName;
  final bool allowExportToDevice;

  @override
  State<SecureDocumentViewerScreen> createState() =>
      _SecureDocumentViewerScreenState();
}

class _SecureDocumentViewerScreenState extends State<SecureDocumentViewerScreen> {
  PdfControllerPinch? _pdfController;
  late final ViewableDocumentKind _kind;
  late final Future<Object?> _officeFuture;
  late final _OfficeStyle _officeStyle;

  @override
  void initState() {
    super.initState();
    _kind = viewableKindFor(widget.fileName, widget.mimeType);
    _officeStyle = _OfficeStyle.forKind(_kind);
    if (_kind == ViewableDocumentKind.pdf) {
      _pdfController = PdfControllerPinch(
        document: PdfDocument.openData(widget.bytes),
      );
    }
    _officeFuture = _buildOfficeFuture();
  }

  Future<Object?> _buildOfficeFuture() async {
    switch (_kind) {
      case ViewableDocumentKind.docx:
        return extractDocxText(widget.bytes);
      case ViewableDocumentKind.xlsx:
        return extractXlsxTables(widget.bytes);
      case ViewableDocumentKind.pptx:
        return extractPptxSlidesText(widget.bytes);
      default:
        return null;
    }
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    await FileSaver.saveAndOpen(widget.bytes, widget.fileName);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1419),
      appBar: AppBar(
        title: Text(
          widget.fileName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (widget.allowExportToDevice)
            IconButton(
              tooltip: 'Enregistrer sur l\'appareil',
              onPressed: _export,
              icon: const Icon(Icons.download_rounded),
            ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: _buildViewer(context)),
          if (widget.watermarkLabel.isNotEmpty)
            Positioned.fill(
              child: ConfidentialWatermark(
                label: widget.watermarkLabel,
                userEmail: widget.userEmail,
                organisationName: widget.organisationName,
                // Utilise l'opacité par défaut (0.025) définie dans le widget
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildViewer(BuildContext context) {
    switch (_kind) {
      case ViewableDocumentKind.pdf:
        return PdfViewPinch(
          controller: _pdfController!,
          scrollDirection: Axis.vertical,
        );
      case ViewableDocumentKind.image:
        return ColoredBox(
          color: Colors.black,
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 4,
            child: Center(
              child: Image.memory(
                widget.bytes,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) =>
                    _unsupportedBody(context),
              ),
            ),
          ),
        );
      case ViewableDocumentKind.docx:
      case ViewableDocumentKind.xlsx:
      case ViewableDocumentKind.pptx:
        return _officeBody(context);
      case ViewableDocumentKind.unsupported:
        return _unsupportedBody(context);
    }
  }

  Widget _officeBody(BuildContext context) {
    return FutureBuilder<Object?>(
      future: _officeFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return _unsupportedBody(context);
        }
        final data = snap.data;
        if (_kind == ViewableDocumentKind.docx) {
          final text = (data is String) ? data : '';
          return _textPreviewScaffold(
            context,
            title: 'Document Word',
            subtitle: 'Lecture intégrée',
            accent: _officeStyle.accent,
            chip: 'DOCX',
            icon: _officeStyle.icon,
            child: Text(
              text.isEmpty ? 'Aucun texte extractible.' : text,
              style: const TextStyle(fontSize: 14, height: 1.45),
            ),
          );
        }
        if (_kind == ViewableDocumentKind.pptx) {
          final slides = (data is List<PptxSlidePreview>) ? data : const <PptxSlidePreview>[];
          return _textPreviewScaffold(
            context,
            title: 'Présentation PowerPoint',
            subtitle: '${slides.length} slide(s)',
            accent: _officeStyle.accent,
            chip: 'PPTX',
            icon: _officeStyle.icon,
            child: Column(
              children: [
                for (final s in slides)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: _officeStyle.accent.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    _officeStyle.icon,
                                    color: _officeStyle.accent,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Slide ${s.index}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF081A2F),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              s.text.isEmpty ? 'Aucun texte.' : s.text,
                              style: const TextStyle(height: 1.45),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }
        final tables = (data is Map<String, List<List<String>>>)
            ? data
            : const <String, List<List<String>>>{};
        if (tables.isEmpty) {
          return _textPreviewScaffold(
            context,
            title: 'Classeur Excel',
            subtitle: 'Aperçu',
            accent: _officeStyle.accent,
            chip: 'XLSX',
            icon: _officeStyle.icon,
            child: const Text('Aucune feuille lisible.'),
          );
        }
        final sheetNames = tables.keys.toList();
        return DefaultTabController(
          length: sheetNames.length,
          child: Column(
            children: [
              _buildOfficeHeaderBar(
                title: 'Classeur Excel',
                subtitle: '${sheetNames.length} feuille(s)',
                chip: 'XLSX',
                accent: _officeStyle.accent,
                icon: _officeStyle.icon,
                extra: TabBar(
                  isScrollable: true,
                  dividerColor: Colors.transparent,
                  tabs: [for (final n in sheetNames) Tab(text: n)],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    for (final name in sheetNames)
                      _excelTableView(context, tables[name] ?? const []),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _textPreviewScaffold(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String chip,
    required Color accent,
    required IconData icon,
    required Widget child,
  }) {
    return ColoredBox(
      color: const Color(0xFF0F1419),
      child: SafeArea(
        child: Column(
          children: [
            _buildOfficeHeaderBar(
              title: title,
              subtitle: subtitle,
              chip: chip,
              accent: accent,
              icon: icon,
            ),
            Expanded(
              child: Scrollbar(
                thumbVisibility: true,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 980),
                      child: Material(
                        color: const Color(0xFFF5F7FB),
                        borderRadius: BorderRadius.circular(22),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOfficeHeaderBar({
    required String title,
    required String subtitle,
    required String chip,
    required Color accent,
    required IconData icon,
    Widget? extra,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1419),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accent.withValues(alpha: 0.22)),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.70),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: accent.withValues(alpha: 0.22)),
                ),
                child: Text(
                  chip,
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.7,
                    fontWeight: FontWeight.w900,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          if (extra != null) ...[
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: extra),
          ],
        ],
      ),
    );
  }

  Widget _excelTableView(BuildContext context, List<List<String>> rows) {
    final theme = Theme.of(context);
    final headerStyle = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w800,
      color: const Color(0xFF081A2F),
    );

    if (rows.isEmpty) {
      return const Center(child: Text('Feuille vide.'));
    }
    final colCount = rows.map((r) => r.length).fold<int>(0, (a, b) => a > b ? a : b);

    return ColoredBox(
      color: const Color(0xFF0F1419),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Material(
              color: const Color(0xFFF5F7FB),
              borderRadius: BorderRadius.circular(22),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Scrollbar(
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    child: Scrollbar(
                      thumbVisibility: true,
                      notificationPredicate: (n) => n.depth == 1,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minWidth: colCount * 140),
                          child: Table(
                            border: TableBorder.all(
                              color: Colors.blueGrey.withValues(alpha: 0.20),
                            ),
                            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                            columnWidths: {
                              for (var c = 0; c < colCount; c++)
                                c: const FixedColumnWidth(140),
                            },
                            children: [
                              for (var r = 0; r < rows.length; r++)
                                TableRow(
                                  decoration: BoxDecoration(
                                    color: r == 0
                                        ? Colors.white
                                        : (r.isEven
                                            ? const Color(0xFFFDFEFF)
                                            : const Color(0xFFF8FAFD)),
                                  ),
                                  children: [
                                    for (var c = 0; c < colCount; c++)
                                      Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: Text(
                                          c < rows[r].length ? rows[r][c] : '',
                                          maxLines: 5,
                                          overflow: TextOverflow.ellipsis,
                                          style: r == 0 ? headerStyle : null,
                                        ),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _unsupportedBody(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF5F7FB),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.insert_drive_file_rounded,
                size: 64,
                color: Colors.blueGrey[400],
              ),
              const SizedBox(height: 16),
              Text(
                'Aperçu non disponible pour ce format.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: const Color(0xFF081A2F),
                    ),
              ),
              const SizedBox(height: 12),
              if (widget.allowExportToDevice)
                FilledButton.icon(
                  onPressed: _export,
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Enregistrer sur l\'appareil'),
                )
              else
                Text(
                  'Votre rôle ne permet pas d\'exporter ce fichier vers '
                  'l\'appareil. Contactez un administrateur si nécessaire.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.blueGrey[700], height: 1.35),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfficeStyle {
  const _OfficeStyle(this.icon, this.accent);

  final IconData icon;
  final Color accent;

  static _OfficeStyle forKind(ViewableDocumentKind kind) {
    return switch (kind) {
      ViewableDocumentKind.docx => const _OfficeStyle(
          Icons.description_rounded,
          Color(0xFF1F4EAA),
        ),
      ViewableDocumentKind.xlsx => const _OfficeStyle(
          Icons.grid_on_rounded,
          Color(0xFF1E8E5A),
        ),
      ViewableDocumentKind.pptx => const _OfficeStyle(
          Icons.slideshow_rounded,
          Color(0xFFD35400),
        ),
      ViewableDocumentKind.pdf => _OfficeStyle(
          Icons.picture_as_pdf_rounded,
          Colors.red.shade700,
        ),
      ViewableDocumentKind.image => _OfficeStyle(
          Icons.image_rounded,
          Colors.blue.shade700,
        ),
      _ => const _OfficeStyle(Icons.insert_drive_file_rounded, Color(0xFF0052CC)),
    };
  }
}

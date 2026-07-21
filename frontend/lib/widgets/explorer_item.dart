import 'package:flutter/material.dart';
import '../models/nature_document.dart';
import '../theme/app_theme.dart';

class ExplorerItem extends StatefulWidget {
  final String label;
  final bool isDossier;
  final String? mimeType;
  final String? nature;
  final String? natureLibelle;
  final VoidCallback onTap;
  final VoidCallback? onShare;
  final VoidCallback? onDelete;

  const ExplorerItem({
    super.key,
    required this.label,
    required this.isDossier,
    this.mimeType,
    this.nature,
    this.natureLibelle,
    required this.onTap,
    this.onShare,
    this.onDelete,
  });

  @override
  State<ExplorerItem> createState() => _ExplorerItemState();
}

class _ExplorerItemState extends State<ExplorerItem> {
  bool _hover = false;

  String _fileTypeLabel() {
    if (widget.isDossier) return 'Dossier';
    final n = widget.label.toLowerCase();
    final m = (widget.mimeType ?? '').toLowerCase();
    if (m.contains('pdf') || n.endsWith('.pdf')) return 'PDF';
    if (m.startsWith('image/') ||
        n.endsWith('.png') ||
        n.endsWith('.jpg') ||
        n.endsWith('.jpeg') ||
        n.endsWith('.gif') ||
        n.endsWith('.webp') ||
        n.endsWith('.bmp')) {
      return 'Image';
    }
    if (m.contains('wordprocessingml') || n.endsWith('.docx')) return 'Word';
    if (m.contains('spreadsheetml') || n.endsWith('.xlsx')) return 'Excel';
    if (m.contains('presentationml') || n.endsWith('.pptx')) return 'PowerPoint';
    if (m.contains('text/') || n.endsWith('.txt') || n.endsWith('.md')) return 'Texte';
    if (m.contains('zip') || n.endsWith('.zip')) return 'Archive';
    return 'Document';
  }

  String _fileTypeShort() {
    if (widget.isDossier) return 'DOS';
    final label = _fileTypeLabel();
    switch (label) {
      case 'PDF':
        return 'PDF';
      case 'Image':
        return 'IMG';
      case 'Word':
        return 'DOCX';
      case 'Excel':
        return 'XLSX';
      case 'PowerPoint':
        return 'PPTX';
      case 'Texte':
        return 'TXT';
      case 'Archive':
        return 'ZIP';
      default:
        return 'DOC';
    }
  }

  Color _fileTypePillBg(Color accent) => accent.withValues(alpha: 0.10);

  Widget _buildTypePill(Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _fileTypePillBg(accent),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Text(
        _fileTypeShort(),
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 0.6,
          fontWeight: FontWeight.w900,
          color: accent,
        ),
      ),
    );
  }

  IconData _getIcon() {
    if (widget.isDossier) return Icons.folder_rounded;
    final n = widget.label.toLowerCase();
    final m = (widget.mimeType ?? '').toLowerCase();
    if (m.contains('pdf') || n.endsWith('.pdf')) return Icons.picture_as_pdf_rounded;
    if (m.startsWith('image/') ||
        n.endsWith('.png') ||
        n.endsWith('.jpg') ||
        n.endsWith('.jpeg') ||
        n.endsWith('.gif') ||
        n.endsWith('.webp') ||
        n.endsWith('.bmp')) {
      return Icons.image_rounded;
    }
    if (m.contains('wordprocessingml') || n.endsWith('.docx')) return Icons.description_rounded;
    if (m.contains('spreadsheetml') || n.endsWith('.xlsx')) return Icons.grid_on_rounded;
    if (m.contains('presentationml') || n.endsWith('.pptx')) return Icons.slideshow_rounded;
    if (m.contains('text/') || n.endsWith('.txt') || n.endsWith('.md')) return Icons.notes_rounded;
    if (m.contains('zip') || n.endsWith('.zip')) return Icons.folder_zip_rounded;
    switch (widget.nature) {
      case 'FACTURE':
        return Icons.receipt_long_rounded;
      case 'CONTRAT':
        return Icons.assignment_rounded;
      case 'CARTE_IDENTITE':
        return Icons.badge_rounded;
      case 'CERTIFICAT_MEDICAL':
        return Icons.medical_services_rounded;
      case 'RELEVE_BANCAIRE':
        return Icons.account_balance_rounded;
      case 'DIPLOME':
        return Icons.school_rounded;
      default:
        return Icons.description_rounded;
    }
  }

  Color _getColor() {
    if (widget.isDossier) return const Color(0xFF0052CC);
    final n = widget.label.toLowerCase();
    final m = (widget.mimeType ?? '').toLowerCase();
    if (m.contains('pdf') || n.endsWith('.pdf')) return Colors.red.shade700;
    if (m.startsWith('image/') ||
        n.endsWith('.png') ||
        n.endsWith('.jpg') ||
        n.endsWith('.jpeg') ||
        n.endsWith('.gif') ||
        n.endsWith('.webp') ||
        n.endsWith('.bmp')) {
      return Colors.blue.shade700;
    }
    if (m.contains('wordprocessingml') || n.endsWith('.docx')) return const Color(0xFF1F4EAA);
    if (m.contains('spreadsheetml') || n.endsWith('.xlsx')) return const Color(0xFF1E8E5A);
    if (m.contains('presentationml') || n.endsWith('.pptx')) return const Color(0xFFD35400);
    switch (widget.nature) {
      case 'FACTURE':
        return Colors.orange;
      case 'CONTRAT':
        return Colors.teal;
      case 'CARTE_IDENTITE':
        return Colors.indigo;
      case 'CERTIFICAT_MEDICAL':
        return Colors.redAccent;
      case 'RELEVE_BANCAIRE':
        return Colors.green.shade700;
      case 'DIPLOME':
        return Colors.purple;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _getColor();
    final isPhone = MediaQuery.of(context).size.width < 420;
    final icon = _getIcon();
    final docNature =
        NatureDocumentOption.labelForApi(widget.nature, widget.natureLibelle);
    final typeLabel = _fileTypeLabel();
    final sub = widget.isDossier
        ? typeLabel
        : (docNature.isEmpty ? typeLabel : '$typeLabel • $docNature');

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.only(bottom: 12),
        transform: Matrix4.translationValues(0.0, _hover ? -2.0 : 0.0, 0.0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: ListTile(
          onTap: widget.onTap,
          minLeadingWidth: 0,
          contentPadding: EdgeInsets.symmetric(
            horizontal: isPhone ? 10 : 14,
            vertical: 6,
          ),
          leading: Container(
            width: isPhone ? 40 : 46,
            height: isPhone ? 40 : 46,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: isPhone ? 23 : 26),
          ),
          title: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          subtitle: Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!widget.isDossier && !isPhone) ...[
                _buildTypePill(color),
                const SizedBox(width: 4),
              ],
              if (widget.onShare != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.share_rounded, size: 20),
                  onPressed: widget.onShare,
                  color: AppColors.textMuted,
                  tooltip: 'Partager',
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  widget.onDelete != null
                      ? Icons.more_vert_rounded
                      : Icons.chevron_right_rounded,
                  size: 20,
                ),
                onPressed: widget.onDelete ?? widget.onTap,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

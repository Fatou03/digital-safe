import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart' as crypto_lib;
import 'package:flutter/material.dart';
import '../models/document.dart';
import '../services/api_service.dart';
import '../services/encryption_service.dart';
import '../services/file_saver.dart';
import 'secure_document_viewer_screen.dart';

class ShareAccessScreen extends StatefulWidget {
  const ShareAccessScreen({
    super.key,
    required this.token,
    this.linkKeyBase64,
  });

  final String token;
  final String? linkKeyBase64;

  @override
  State<ShareAccessScreen> createState() => _ShareAccessScreenState();
}

class _ShareAccessScreenState extends State<ShareAccessScreen> {
  final ApiService _apiService = ApiService();
  final EncryptionService _encryptionService = EncryptionService();
  bool _isLoading = true;
  bool _busy = false;
  String? _error;
  Document? _document;

  @override
  void initState() {
    super.initState();
    _loadDocument();
  }

  Future<void> _loadDocument() async {
    try {
      final doc = await _apiService.accessByLink(widget.token);
      if (!mounted) {
        return;
      }
      setState(() {
        _document = doc;
        _error = null;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<Uint8List?> _decryptToBytes({required bool forExport}) async {
    if (_document == null || widget.linkKeyBase64 == null) {
      return null;
    }

    final encryptedBytes = forExport
        ? await _apiService.downloadDocumentPublic(_document!.id, widget.token)
        : await _apiService.viewDocumentPublic(_document!.id, widget.token);

    final linkKeyBytes = _decodeFlexibleBase64(widget.linkKeyBase64!);
    final linkKey = crypto_lib.SecretKey(linkKeyBytes);

    final wrappedDEK = base64Decode(_document!.encryptedDEK);
    final nonce = wrappedDEK.sublist(0, 12);
    final mac = wrappedDEK.sublist(wrappedDEK.length - 16);
    final cipherText = wrappedDEK.sublist(12, wrappedDEK.length - 16);

    final aes = crypto_lib.AesGcm.with256bits();
    final dekBytes = await aes.decrypt(
      crypto_lib.SecretBox(
        cipherText,
        nonce: nonce,
        mac: crypto_lib.Mac(mac),
      ),
      secretKey: linkKey,
    );

    final decryptedBytes = await _encryptionService.decryptData(
      encryptedBytes,
      crypto_lib.SecretKey(dekBytes),
      base64Decode(_document!.ivFile),
      base64Decode(_document!.macFile),
    );

    final signature = _encryptionService.generateSignature(decryptedBytes);
    if (signature != _document!.signature) {
      throw Exception('Controle d\'integrite echoue');
    }

    return decryptedBytes;
  }

  Future<void> _openInViewer() async {
    if (_document == null || widget.linkKeyBase64 == null) {
      return;
    }

    setState(() => _busy = true);
    try {
      final bytes = await _decryptToBytes(forExport: false);
      if (!mounted || bytes == null) {
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => SecureDocumentViewerScreen(
            bytes: bytes,
            fileName: _document!.nom,
            mimeType: _document!.mimeType,
            watermarkLabel: _document!.nom,
            userEmail: null, // Shared link - no user tracking
            organisationName: null,
            allowExportToDevice: _document!.canDownload,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Impossible de recuperer le document: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _downloadToDevice() async {
    if (_document == null || widget.linkKeyBase64 == null) {
      return;
    }

    setState(() => _busy = true);
    try {
      final bytes = await _decryptToBytes(forExport: true);
      if (!mounted || bytes == null) {
        return;
      }
      await FileSaver.saveAndOpen(bytes, _document!.nom);
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Impossible de recuperer le document: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Uint8List _decodeFlexibleBase64(String value) {
    try {
      return base64Url.decode(value);
    } catch (_) {
      final normalized = value.replaceAll('-', '+').replaceAll('_', '/');
      return base64.decode(base64.normalize(normalized));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Acces securise')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFECF4FA), Color(0xFFF8FAFD)],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Card(
                elevation: 8,
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: _isLoading
                      ? const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 16),
                            Text('Preparation de l\'acces...'),
                          ],
                        )
                      : _error != null
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.link_off_rounded,
                                  size: 54,
                                  color: scheme.error,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Lien invalide ou expire',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _error!,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 88,
                                  height: 88,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF0A223D), Color(0xFF14426E)],
                                    ),
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  child: const Icon(
                                    Icons.lock_open_rounded,
                                    color: Colors.white,
                                    size: 42,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  _document!.nom,
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Document partage via lien securise',
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    _ShareBadge(text: _document!.nature),
                                    _ShareBadge(
                                      text: '${(_document!.taille / 1024).toStringAsFixed(1)} KB',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 26),
                                if (widget.linkKeyBase64 == null)
                                  Text(
                                    'La cle de dechiffrement manque dans l\'URL. Ce lien ne peut pas etre ouvert de facon sure.',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: scheme.error,
                                    ),
                                    textAlign: TextAlign.center,
                                  )
                                else
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      SizedBox(
                                        height: 52,
                                        child: FilledButton.icon(
                                          onPressed:
                                              (_busy || _isLoading) ? null : _openInViewer,
                                          icon: _busy
                                              ? const SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                                )
                                              : const Icon(Icons.visibility_rounded),
                                          label: const Text('Consulter dans l\'application'),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      // Download button - only show if allowed
                                      if (_document?.canDownload == true)
                                        SizedBox(
                                          height: 48,
                                          child: OutlinedButton.icon(
                                            onPressed:
                                                (_busy || _isLoading) ? null : _downloadToDevice,
                                            icon: const Icon(Icons.download_rounded),
                                            label: const Text('Enregistrer sur l\'appareil'),
                                          ),
                                        )
                                      else
                                        Tooltip(
                                          message: 'Le telechargement n\'est pas autorise pour ce document partage',
                                          child: SizedBox(
                                            height: 48,
                                            child: OutlinedButton.icon(
                                              onPressed: null, // Disabled
                                              icon: const Icon(Icons.download_rounded),
                                              label: const Text('Telechargement desactive'),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: scheme.onSurface.withValues(alpha: 0.38),
                                              ),
                                            ),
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
    );
  }
}

class _ShareBadge extends StatelessWidget {
  const _ShareBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge,
      ),
    );
  }
}

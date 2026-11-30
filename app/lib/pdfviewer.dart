import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';

import 'main.dart' show navy, muted, appToast;
import 'pdfcover.dart' show looksPdf;

const _files = MethodChannel('com.marmina.scouts/files');

/// Reads the PDF inside the app: "افتح" shows the document here, and the
/// download button saves a copy on the phone. The bytes are checked before
/// they are shown, so an error page from the storage provider is reported as
/// "not available" instead of being displayed as the document.
class PdfViewerPage extends StatefulWidget {
  final String url;
  final String title;
  const PdfViewerPage({super.key, required this.url, required this.title});

  @override
  State<PdfViewerPage> createState() => _PdfViewerPageState();
}

class _PdfViewerPageState extends State<PdfViewerPage> {
  Uint8List? _bytes;
  PdfControllerPinch? _ctl;
  bool _loading = true;
  bool _failed = false;
  bool _saving = false;
  int _page = 1, _pages = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    try { _ctl?.dispose(); } catch (_) {}
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await http.get(Uri.parse(widget.url)).timeout(const Duration(seconds: 40));
      if (r.statusCode != 200 || !looksPdf(r.bodyBytes)) throw 'unusable file';
      final ctl = PdfControllerPinch(document: PdfDocument.openData(r.bodyBytes));
      if (!mounted) return;
      setState(() { _bytes = r.bodyBytes; _ctl = ctl; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _loading = false; _failed = true; });
    }
  }

  Future<void> _save() async {
    final b = _bytes;
    if (b == null || _saving) return;
    setState(() => _saving = true);
    try {
      final name = '${widget.title.trim().isEmpty ? 'scouts' : widget.title.trim()}.pdf';
      await _files.invokeMethod<String>('savePdf', {'bytes': b, 'name': name});
      if (mounted) appToast(context, 'الملف اتحفظ في التنزيلات ✓');
    } catch (_) {
      if (mounted) appToast(context, 'مقدرتش أحفظ الملف', true);
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final ctl = _ctl;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F2FB),
        appBar: AppBar(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          actions: [
            if (ctl != null)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Center(child: Text('$_page / $_pages', style: const TextStyle(fontSize: 13))),
              ),
            IconButton(
              tooltip: 'تحميل',
              onPressed: _bytes == null || _saving ? null : _save,
              icon: const Icon(Icons.download_rounded),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed || ctl == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.picture_as_pdf_outlined, size: 44, color: muted),
                        const SizedBox(height: 12),
                        const Text('الملف مش متاح دلوقتي، جرّب تاني', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: navy)),
                        const SizedBox(height: 14),
                        FilledButton(onPressed: () { setState(() { _loading = true; _failed = false; }); _load(); }, child: const Text('جرّب تاني')),
                      ]),
                    ),
                  )
                : PdfViewPinch(
                    controller: ctl,
                    padding: 8,
                    onDocumentLoaded: (doc) { if (mounted) setState(() => _pages = doc.pagesCount); },
                    onPageChanged: (p) { if (mounted) setState(() => _page = p); },
                  ),
      ),
    );
  }
}

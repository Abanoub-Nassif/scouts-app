import 'package:background_downloader/background_downloader.dart';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'data.dart';
import 'downloads.dart';
import 'site_sheet.dart';
import 'site_tokens.dart';
import 'main.dart' show TapScale;

/// site #pg-read: top bar (back + title), .rd-bar (page / fit / download), .rd-stage with the pages
class ReaderPage extends StatefulWidget {
  final LibItem l;
  const ReaderPage(this.l, {super.key});
  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final ctl = PdfViewerController();
  late final PdfTextSearcher searcher = PdfTextSearcher(ctl)..addListener(_sr);
  final searchCtl = TextEditingController();
  bool searching = false, full = false;
  void _sr() { if (mounted) setState(() {}); }
  Future<void> _jump(BuildContext c) async {
    final t = Site.of(c);
    final tc = TextEditingController(text: '$cur');
    final n = await showDialog<int>(context: c, builder: (d) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
      backgroundColor: t.dark ? const Color(0xFF16142B) : const Color(0xFFFFFAF0),
      title: Text('روح لصفحة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: t.heading)),
      content: TextField(controller: tc, autofocus: true, keyboardType: TextInputType.number, style: TextStyle(color: t.heading), decoration: InputDecoration(hintText: '1 - $total', hintStyle: TextStyle(color: t.muted)), onSubmitted: (v) => Navigator.pop(d, int.tryParse(v))),
      actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text('إلغاء', style: TextStyle(color: t.muted))), TextButton(onPressed: () => Navigator.pop(d, int.tryParse(tc.text)), child: Text('روح', style: TextStyle(color: t.navy, fontWeight: FontWeight.w800)))],
    )));
    if (n != null && n >= 1 && n <= total) ctl.goToPage(pageNumber: n);
  }
  void _toggleFull() {
    setState(() => full = !full);
    SystemChrome.setEnabledSystemUIMode(full ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }
  int cur = 1, total = 1;
  bool err = false;
  String? localPath;
  bool dlFailed = false;
  /// where the phone's own copy landed after a download
  String dlPath = '';

  void _sync() {
    if (!ctl.isReady) return;
    final n = ctl.pageNumber ?? 1, tt = ctl.pageCount;
    if (n != cur || tt != total) setState(() { cur = n; total = tt; });
  }

  @override
  void initState() {
    super.initState();
    ctl.addListener(_sync);
    downloads.addListener(_dlChanged);
    _loadLocal();
  }
  Future<void> _loadLocal() async { final p = await downloads.pathOf(widget.l); if (mounted && p != localPath) setState(() => localPath = p); }
  void _dlChanged() { if (mounted) setState(() {}); }
  @override
  void dispose() { if (full) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge); searcher.removeListener(_sr); searcher.dispose(); searchCtl.dispose(); downloads.removeListener(_dlChanged); ctl.removeListener(_sync); super.dispose(); }

  Widget _rdBtn(BuildContext c, Widget child, VoidCallback? onTap, {double minW = 40, double padH = 10}) {
    final t = Site.of(c);
    return TapScale(
      scale: .94,
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? .4 : 1,
        child: Container(
          constraints: BoxConstraints(minWidth: minW), height: 40,
          padding: EdgeInsets.symmetric(horizontal: padH), alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: t.dark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF), border: Border.all(color: t.line)),
          child: child,
        ),
      ),
    );
  }

  /// the row is one line on a 360px phone, so whatever is not used on every page
  /// (fit, search, fullscreen) moves behind the ⋮ button
  Future<void> _moreMenu(BuildContext c) => showSiteDialog<void>(
        context: c,
        builder: (c) => SiteSheet(
          title: 'خيارات العرض',
          sub: 'صفحة $cur من $total',
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _menuRow(c, Icons.fit_screen, 'ملائم للشاشة', ctl.isReady ? () { Navigator.of(c).pop(); ctl.goToPage(pageNumber: cur); } : null),
            const SizedBox(height: 8),
            _menuRow(c, Icons.search, searching ? 'اقفل البحث' : 'دوّر في الملف', () { Navigator.of(c).pop(); setState(() { searching = !searching; if (!searching) { searcher.resetTextSearch(); searchCtl.clear(); } }); }),
            const SizedBox(height: 8),
            _menuRow(c, full ? Icons.fullscreen_exit : Icons.fullscreen, full ? 'اقفل ملء الشاشة' : 'ملء الشاشة', () { Navigator.of(c).pop(); _toggleFull(); }),
          ]),
        ),
      );

  Widget _menuRow(BuildContext c, IconData icon, String label, VoidCallback? onTap) {
    final t = Site.of(c);
    return TapScale(
      scale: .97,
      onTap: onTap,
      child: Container(
        height: 48, padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: t.dark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF), border: Border.all(color: t.line)),
        child: Row(children: [
          Icon(icon, size: 20, color: t.navy),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: t.heading))),
        ]),
      ),
    );
  }

  /// site .btn.dlprog: white pill with a progress fill; once saved it offers "open now" and removal
  Widget _downloadBtn(BuildContext c, LibItem l, Color navyT) {
    final t = Site.of(c);
    final prog = downloads.progress[l.id];
    final saved = downloads.has(l.id);
    final busy = prog != null;
    Widget pill(String label, VoidCallback? on, {bool pri = false, double? fill}) => TapScale(
          scale: .97,
          onTap: on,
          child: Container(
            height: 40, alignment: Alignment.center, clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: pri ? t.priGrad : null,
              color: pri ? null : (t.dark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF)),
              border: pri ? null : Border.all(color: t.line, width: 1.5),
            ),
            child: Stack(alignment: Alignment.center, children: [
              if (fill != null) Positioned.fill(child: Align(alignment: AlignmentDirectional.centerStart, child: FractionallySizedBox(widthFactor: fill.clamp(0.0, 1.0), child: Container(color: const Color(0x294A3D99))))),
              Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: pri ? Colors.white : navyT)),
            ]),
          ),
        );
    if (saved && !busy && !kIsWeb) {
      return Row(children: [
        Expanded(flex: 3, child: pill('افتح الملف دلوقتي', () async {
          final p = await downloads.pathOf(l);
          if (p != null) { await FileDownloader().openFile(filePath: p); }
        }, pri: true)),
        const SizedBox(width: 8),
        Expanded(flex: 2, child: pill('مسح من الموبايل', () async { await downloads.remove(l); })),
      ]);
    }
    final label = busy ? 'بينزّل… ${(prog * 100).round()}٪' : dlFailed ? 'التنزيل فشل، جرّب تاني' : 'تحميل';
    return pill(label, busy || kIsWeb ? () { if (kIsWeb && l.url.isNotEmpty) launchUrl(Uri.parse(l.url), mode: LaunchMode.externalApplication); } : () async {
      setState(() => dlFailed = false);
      final ok = await downloads.download(l);
      if (mounted && !ok) setState(() => dlFailed = true);
      if (ok) {
        final where = await downloads.export(l);
        if (mounted && where != null) setState(() => dlPath = where);
      }
    }, pri: !busy, fill: busy ? prog : null);
  }

  PdfViewerParams _params(SiteTheme t) => PdfViewerParams(
        backgroundColor: Colors.transparent,
        margin: 8,
        maxScale: 4,
        onViewerReady: (doc, controller) => _sync(),
        pagePaintCallbacks: [searcher.pageTextMatchPaintCallback],
        loadingBannerBuilder: (ctx, bytes, total) => Center(child: Text('بيجهّز الملف…', style: TextStyle(fontSize: 15, color: t.muted))),
        errorBannerBuilder: (ctx, e, st, ref) => Center(child: Padding(padding: const EdgeInsets.all(16), child: Text('الملف مش راضي يفتح، جرّب تاني', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.9, color: t.muted)))),
      );

  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final l = widget.l;
    final navyT = t.dark ? const Color(0xFFD4CFFF) : t.navy;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(children: [
        if (!full) ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              decoration: BoxDecoration(
                gradient: t.dark ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xCC080712), Color(0x80080712)]) : null,
                color: t.dark ? null : const Color(0xE0FFFAF0),
                border: t.dark ? const Border(bottom: BorderSide(color: Color(0x0FFFFFFF))) : null,
              ),
              padding: const EdgeInsets.fromLTRB(M.padX, 12, M.padX, 10),
              child: SafeArea(
                bottom: false,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(children: [
                    TapScale(
                      scale: .88,
                      onTap: () => Navigator.of(c).pop(),
                      child: Container(
                        width: 40, height: 40, alignment: Alignment.center,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: t.dark ? const Color(0x12FFFFFF) : const Color(0xBFFFFFFF), border: Border.all(color: t.line)),
                        child: Icon(Icons.arrow_forward, size: 20, color: navyT),
                      ),
                    ),
                    Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text(prettyTitle(l.title, kind: 'ملف', ts: l.ts), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: t.heading, height: 1.4)))),
                    const SizedBox(width: 40),
                  ]),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(M.padX - 2, 8, M.padX - 2, 6),
          child: Row(children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TapScale(scale: .96, onTap: ctl.isReady ? () => _jump(c) : null, child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('صفحة', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: navyT)),
                  const SizedBox(width: 5),
                  Text('$cur', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navyT)),
                  const SizedBox(width: 5),
                  Text('من', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: navyT)),
                  const SizedBox(width: 5),
                  Text('$total', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navyT)),
                ]))),
              ),
            ),
            const SizedBox(width: 8),
            _rdBtn(c, Icon(Icons.keyboard_arrow_up, size: 21, color: navyT), ctl.isReady && cur > 1 ? () => ctl.goToPage(pageNumber: cur - 1) : null, minW: 38, padH: 8),
            const SizedBox(width: 4),
            _rdBtn(c, Icon(Icons.keyboard_arrow_down, size: 21, color: navyT), ctl.isReady && cur < total ? () => ctl.goToPage(pageNumber: cur + 1) : null, minW: 38, padH: 8),
            const SizedBox(width: 4),
            _rdBtn(c, Icon(Icons.zoom_out, size: 20, color: navyT), ctl.isReady ? () => ctl.zoomDown() : null, minW: 38, padH: 8),
            const SizedBox(width: 4),
            _rdBtn(c, Icon(Icons.zoom_in, size: 20, color: navyT), ctl.isReady ? () => ctl.zoomUp() : null, minW: 38, padH: 8),
            const SizedBox(width: 4),
            _rdBtn(c, Icon(Icons.more_horiz, size: 22, color: navyT), () => _moreMenu(c), minW: 38, padH: 8),
          ]),
        ),
        if (searching) Padding(
          padding: const EdgeInsets.fromLTRB(M.padX - 2, 0, M.padX - 2, 8),
          child: Row(children: [
            Expanded(child: Container(
              height: 40, padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: t.dark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF), border: Border.all(color: t.line)),
              child: TextField(controller: searchCtl, textInputAction: TextInputAction.search, style: TextStyle(fontSize: 14.5, color: t.heading),
                decoration: InputDecoration(border: InputBorder.none, isCollapsed: true, hintText: 'دوّر في الملف', hintStyle: TextStyle(color: t.muted, fontSize: 14), contentPadding: const EdgeInsets.symmetric(vertical: 12)),
                onChanged: (v) { if (v.trim().isEmpty) { searcher.resetTextSearch(); } else { searcher.startTextSearch(v.trim()); } },
                onSubmitted: (v) { if (v.trim().isNotEmpty) searcher.goToNextMatch(); }),
            )),
            const SizedBox(width: 8),
            Text(searchCtl.text.trim().isEmpty ? '' : searcher.matches.isEmpty ? (searcher.isSearching ? '…' : 'مفيش') : '${(searcher.currentIndex ?? 0) + 1}/${searcher.matches.length}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: navyT)),
            const SizedBox(width: 8),
            _rdBtn(c, Icon(Icons.keyboard_arrow_up, size: 22, color: navyT), searcher.hasMatches ? () => searcher.goToPrevMatch() : null),
            const SizedBox(width: 6),
            _rdBtn(c, Icon(Icons.keyboard_arrow_down, size: 22, color: navyT), searcher.hasMatches ? () => searcher.goToNextMatch() : null),
          ]),
        ),
        if (!full) Padding(
          padding: const EdgeInsets.fromLTRB(M.padX - 2, 0, M.padX - 2, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _downloadBtn(c, l, navyT),
            if (dlPath.isNotEmpty) Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('اتحفظ في التنزيلات · $dlPath', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, height: 1.7, fontWeight: FontWeight.w700, color: t.dark ? const Color(0xFF7EE29A) : const Color(0xFF17724A))),
            ),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(M.padX - 4, 0, M.padX - 4, 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                color: t.dark ? const Color(0x0FFFFFFF) : const Color(0x0F2D2563),
                child: l.url.isEmpty || err
                    ? Center(child: Padding(padding: const EdgeInsets.all(16), child: Text('الملف مش راضي يفتح، جرّب تاني', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.9, color: t.muted))))
                    : (localPath != null ? PdfViewer.file(localPath!, controller: ctl, params: _params(t)) : PdfViewer.uri(
                        Uri.parse(l.url),
                        controller: ctl,
                        params: _params(t),
                      )),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

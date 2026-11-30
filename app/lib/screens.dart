import 'card_export.dart';
import 'crop.dart';
import 'pdfcover.dart';
import 'pdfviewer.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'photo.dart';
import 'dash.dart' show DashPage, siteLink;
import 'package:qr_flutter/qr_flutter.dart';
import 'data.dart';
import 'main.dart' show navy, ink, muted, appToast, PageScroll;

BoxDecoration cardDeco() => BoxDecoration(
      color: const Color(0xC7FFFFFF),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xE6FFFFFF)),
      boxShadow: const [BoxShadow(color: Color(0x1A785A1E), blurRadius: 26, offset: Offset(0, 10))],
    );

bool isNewer(String a, String b) {
  List<int> parse(String v) => RegExp(r'\d+').allMatches(v.split(RegExp(r'[-+]'))[0]).map((m) => int.parse(m.group(0)!)).toList();
  final x = parse(a), y = parse(b);
  for (var i = 0; i < 3; i++) {
    final p = i < x.length ? x[i] : 0, q = i < y.length ? y[i] : 0;
    if (p != q) return p > q;
  }
  return false;
}

class Tag extends StatelessWidget {
  final String text; final bool adm;
  const Tag(this.text, {super.key, this.adm = false});
  @override
  Widget build(BuildContext c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: adm ? const Color(0x1AC9A24A) : const Color(0x142D2563), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: adm ? const Color(0xFF8A6B1F) : navy)),
      );
}

class NewsCard extends StatelessWidget {
  final Post p; final String stageName;
  const NewsCard(this.p, this.stageName, {super.key});
  @override
  Widget build(BuildContext c) {
    final ini = p.by.trim().isEmpty ? 'ق' : p.by.trim().characters.first;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: cardDeco(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(radius: 18, backgroundColor: navy, child: Text(ini, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.by.isEmpty ? 'قادة المجموعة' : p.by, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: navy)),
              const SizedBox(height: 3),
              Row(children: [
                Text(ago(p.ts), style: const TextStyle(fontSize: 13, color: muted)),
                const SizedBox(width: 8),
                Tag(p.adm == 1 ? 'أخبار الأدمنز' : stageName, adm: p.adm == 1),
              ]),
            ]),
          ),
        ]),
        if (p.title.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(p.title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: navy, height: 1.45)),
        ],
        if (p.body.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(p.body, style: const TextStyle(fontSize: 14, color: ink, height: 1.7)),
        ],
        for (final m in p.media) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: m.k == 'img'
                ? Image.network(m.src, fit: BoxFit.cover, height: 170, width: double.infinity, errorBuilder: (_, __, ___) => const SizedBox.shrink())
                : Container(height: 170, color: const Color(0x142D2563), alignment: Alignment.center, child: const Icon(Icons.play_circle_outline, size: 44, color: navy)),
          ),
        ],
      ]),
    );
  }
}

/// Two-column grid whose row height follows the tile width and the user's text size, so nothing overflows.
class LibGrid extends StatelessWidget {
  final List<LibItem> items;
  const LibGrid(this.items, {super.key});
  @override
  Widget build(BuildContext c) => LayoutBuilder(builder: (ctx, bc) {
        final w = (bc.maxWidth - 12) / 2;
        final ts = MediaQuery.textScalerOf(ctx).scale(1.0).clamp(1.0, 1.6);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: w * 3 / 4 + 100 * ts),
          itemBuilder: (_, i) => LibTile(items[i]),
        );
      });
}

/// Opens the file. A PDF is read inside the app (its own viewer, with a separate
/// download button); audio and video play in whatever app the phone uses.
Future<void> openItem(BuildContext c, LibItem l) async {
  if (l.url.isEmpty) { appToast(c, 'الملف ده مش متاح', true); return; }
  if (l.kind == 'pdf') {
    /* the viewer checks the bytes itself and reports a blocked file honestly */
    await Navigator.of(c).push(MaterialPageRoute(builder: (_) => PdfViewerPage(url: l.url, title: l.title)));
    return;
  }
  try { await launchUrl(Uri.parse(l.url), mode: LaunchMode.externalApplication); }
  catch (_) { if (c.mounted) appToast(c, 'مش قادر أفتح الملف', true); }
}

class LibTile extends StatefulWidget {
  final LibItem l;
  const LibTile(this.l, {super.key});
  @override
  State<LibTile> createState() => _LibTileState();
}

class _LibTileState extends State<LibTile> {
  Uint8List? _cover;

  @override
  void initState() {
    super.initState();
    _loadCover();
  }

  @override
  void didUpdateWidget(LibTile old) {
    super.didUpdateWidget(old);
    if (old.l.url != widget.l.url) { _cover = null; _loadCover(); }
  }

  /// PDFs uploaded without a poster get their first page rendered on the device
  Future<void> _loadCover() async {
    final l = widget.l;
    if (l.kind != 'pdf' || l.poster.isNotEmpty || l.url.isEmpty) return;
    final b = await pdfCover(l.url);
    if (!mounted || b == null) return;
    setState(() => _cover = b);
  }

  @override
  Widget build(BuildContext c) {
    final l = widget.l;
    final isPdf = l.kind == 'pdf', isVid = l.kind == 'video';
    final cover = _cover;
    return GestureDetector(
      onTap: () => openItem(c, l),
      child: Container(
      decoration: cardDeco(),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: Container(
            color: const Color(0x0F2D2563),
            alignment: Alignment.center,
            child: l.poster.isNotEmpty
                ? Image.network(l.poster, fit: BoxFit.cover, errorBuilder: (_, __, ___) => cover != null ? Image.memory(cover, fit: BoxFit.cover, gaplessPlayback: true) : Icon(isPdf ? Icons.picture_as_pdf_outlined : isVid ? Icons.play_circle_outline : Icons.graphic_eq, size: 34, color: navy))
                : cover != null
                    ? Image.memory(cover, fit: BoxFit.cover, gaplessPlayback: true)
                    : Icon(isPdf ? Icons.picture_as_pdf_outlined : isVid ? Icons.play_circle_outline : Icons.graphic_eq, size: 34, color: navy),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: navy, height: 1.4)),
            const SizedBox(height: 4),
            Text('${isPdf ? 'PDF' : isVid ? 'فيديو' : 'صوت'}${l.size.isEmpty ? '' : ' · \u2066${l.size}\u2069'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: muted)),
          ]),
        ),
      ]),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text; final VoidCallback? onMore;
  const SectionTitle(this.text, {super.key, this.onMore});
  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 8, 2, 10),
        child: Row(children: [
          Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navy)),
          const Spacer(),
          if (onMore != null)
            GestureDetector(onTap: onMore, child: const Icon(Icons.chevron_left, size: 20, color: navy)),
        ]),
      );
}

class Empty extends StatelessWidget {
  final String text;
  const Empty(this.text, {super.key});
  @override
  Widget build(BuildContext c) => Container(
        padding: const EdgeInsets.symmetric(vertical: 22),
        alignment: Alignment.center,
        child: Text(text, style: const TextStyle(fontSize: 14, color: muted)),
      );
}

class HomeTab extends StatelessWidget {
  final AppData d; final void Function(int) goTab;
  const HomeTab(this.d, this.goTab, {super.key});
  @override
  Widget build(BuildContext c) {
    final pinned = d.posts.where((p) => p.pin == 1).toList();
    final pl = d.library.where((l) => l.pin == 1 && l.kind != 'audio').toList();
    return PageScroll(children: [
      SectionTitle('الأخبار', onMore: () => goTab(1)),
      if (pinned.isEmpty) const Empty('مفيش أخبار مثبّتة') else ...pinned.map((p) => NewsCard(p, d.stageLabel(p.stage))),
      SectionTitle('المكتبة', onMore: () => goTab(2)),
      if (pl.isEmpty)
        const Empty('مفيش ملفات مثبّتة')
      else
        LibGrid(pl),
    ]);
  }
}

class NewsTab extends StatelessWidget {
  final AppData d;
  const NewsTab(this.d, {super.key});
  @override
  Widget build(BuildContext c) {
    final all = d.posts;
    return PageScroll(children: [
      if (all.isEmpty) const Empty('مفيش حاجة هنا لسه') else ...all.map((p) => NewsCard(p, d.stageLabel(p.stage))),
    ]);
  }
}

class LibraryTab extends StatefulWidget {
  final AppData d;
  const LibraryTab(this.d, {super.key});
  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  String f = 'all';
  static const chips = [['all', 'الكل'], ['pdf', 'ملفات PDF'], ['video', 'فيديو'], ['audio', 'صوت']];
  @override
  Widget build(BuildContext c) {
    final items = widget.d.library;
    final shown = f == 'all' ? items : items.where((l) => l.kind == f).toList();
    final audio = shown.where((l) => l.kind == 'audio').toList();
    final rest = shown.where((l) => l.kind != 'audio').toList();
    return PageScroll(children: [
      SizedBox(
        height: 38,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final ch in chips)
            GestureDetector(
              onTap: () => setState(() => f = ch[0]),
              child: Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: f == ch[0] ? navy : const Color(0xCCFFFFFF),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0x1A2D2563)),
                ),
                child: Text(ch[1], style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: f == ch[0] ? Colors.white : navy)),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 14),
      if (rest.isNotEmpty)
        LibGrid(rest),
      if (audio.isNotEmpty) ...[
        const SizedBox(height: 6),
        ...audio.map((l) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: cardDeco(),
              child: Row(children: [
                Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0x142D2563), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.play_arrow_rounded, color: navy)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: navy)),
                  Text('صوت · ${l.dur}', style: const TextStyle(fontSize: 13, color: muted)),
                ])),
              ]),
            )),
      ],
      if (rest.isEmpty && audio.isEmpty) const Empty('مفيش حاجة هنا لسه'),
    ]);
  }
}

class ProfileTab extends StatefulWidget {
  final AppData d; final VoidCallback onLogout;
  const ProfileTab(this.d, this.onLogout, {super.key});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  bool busy = false, checking = false, tokenLoading = true;
  String token = '';

  Future<void> loadToken() async {
    final own = (widget.d.me['tok'] ?? '') as String;
    if (RegExp(r'^[A-Za-z0-9]{24}$').hasMatch(own)) { if (mounted) setState(() { token = own; tokenLoading = false; }); return; }
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        final q = await FirebaseFirestore.instance.collection('qr').where('uid', isEqualTo: uid).limit(1).get();
        if (q.docs.isNotEmpty && mounted) { token = q.docs.first.id; }
      }
    } catch (_) {}
    if (mounted) setState(() => tokenLoading = false);
  }

  /// Looks at the latest GitHub Release of the app; the APK itself is opened in the browser
  /// and its SHA-256 (from the release) is shown so it can be compared after download.
  String appVersion = '';
  Future<void> checkUpdate() async {
    if (checking) return;
    setState(() => checking = true);
    try {
      final cur = (await PackageInfo.fromPlatform()).version;
      if (mounted) setState(() => appVersion = cur);
      // same-origin release manifest on GitHub Pages: no API rate limit
      final r = await http.get(Uri.parse('https://abanoub-nassif.github.io/scouts-app/download/release.json?t=${DateTime.now().millisecondsSinceEpoch}')).timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (r.statusCode != 200) { appToast(context, 'مقدرتش أفحص دلوقتي، جرب بعدين', true); }
      else {
        final j = jsonDecode(r.body) as Map<String, dynamic>;
        final ver = '${j['version'] ?? ''}';
        final uni = (j['universal'] as Map?)?.cast<String, dynamic>() ?? const {};
        final url = '${uni['url'] ?? ''}', sha = '${uni['sha256'] ?? ''}';
        if (ver.isEmpty || url.isEmpty || !isNewer(ver, cur)) { appToast(context, 'إنت على آخر نسخة ✓'); }
        else if (!url.startsWith('https://github.com/Abanoub-Nassif/scouts-app/releases/')) { appToast(context, 'مقدرتش أفحص دلوقتي', true); }
        else {
          await showDialog<void>(context: context, builder: (c) => AlertDialog(
            title: Text('نسخة جديدة $ver'),
            content: Text(sha.isEmpty ? 'اتنزّلها وثبّتها فوق القديمة.' : 'اتنزّلها وثبّتها فوق القديمة.\nSHA-256:\n$sha'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c), child: const Text('بعدين')),
              TextButton(onPressed: () { launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication); Navigator.pop(c); }, child: const Text('نزّل')),
            ],
          ));
        }
      }
    } catch (_) {
      if (mounted) appToast(context, 'مقدرتش أفحص دلوقتي، جرب بعدين', true);
    }
    if (mounted) setState(() => checking = false);
  }

  @override
  void initState() {
    super.initState();
    if (widget.d.demo) // ignore: invalid_use_of_visible_for_testing_member
       { tokenLoading = false; token = widget.d.me['tok'] as String? ?? ''; } else { loadToken(); }
    PackageInfo.fromPlatform().then((i) { if (mounted) setState(() => appVersion = i.version); }).catchError((_) {});
  }

  void toast(String m, [bool err = false]) => appToast(context, m, err);

  Future<void> changePhoto() async {
    if (busy) return;
    try {
      final picked = await pickPhoto();
      if (picked == null || !mounted) return;
      final f = await cropPhoto(context, picked);
      if (f == null) return;
      setState(() => busy = true);
      final up = await uploadImage(f);
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) { toast('مش قادر أحفظ الصورة', true); return; }
      try {
        await FirebaseFirestore.instance.collection('members').doc(uid).update({'photo': up['url']});
        widget.d.updateMe('photo', up['url']!);
        toast('اتحفظت صورتك ✓');
      } on FirebaseException catch (e) {
        // rules decide whether a member may save their own photo
        toast(e.code == 'permission-denied' ? 'الأدمن لازم يسمح بتغيير الصورة' : 'مش قادر أحفظ الصورة', true);
      }
    } catch (_) {
      toast('مش قادر أرفع الصورة', true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void copy(String v) {
    if (v.isEmpty) return;
    Clipboard.setData(ClipboardData(text: v));
    toast('اتنسخ ✓');
  }

  @override
  Widget build(BuildContext c) {
    final d = widget.d;
    final code = (d.me['code'] ?? '') as String;
    final tk = token;
    return PageScroll(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment(-.35, -1), end: Alignment(.35, 1), colors: [Colors.white, Color(0xFFFBF1DA)]),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0x59B98A3E)),
          boxShadow: const [BoxShadow(color: Color(0x29785A1E), blurRadius: 30, offset: Offset(0, 14))],
        ),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Image.asset('assets/icons/logo-emblem-512.webp', height: 54, fit: BoxFit.contain),
            const SizedBox(width: 8),
            const Text('كارت العضوية', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: navy)),
          ]),
          const SizedBox(height: 9),
          Container(height: 1, color: const Color(0x1F2D2563)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
            child: tk.isEmpty
                ? SizedBox(width: 200, height: 200, child: Center(child: Text(tokenLoading ? 'بنجهّز الكارت…' : 'الكارت مش جاهز\nمفيش توكن للعضو ده لسه', textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: muted, height: 1.7))))
                : QrImageView(data: siteLink(tk), size: 200, padding: EdgeInsets.zero, backgroundColor: Colors.white, eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF14274A)), dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF14274A))),
          ),
          const SizedBox(height: 10),
          Text(d.titledName(d.me), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy)),
          const SizedBox(height: 4),
          Text(d.stageLabelOf(d.me), style: const TextStyle(fontSize: 14.5, color: muted)),
          if (code.isNotEmpty) ...[
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => copy(code),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(code, style: const TextStyle(fontSize: 14, color: muted, letterSpacing: 1)),
                const SizedBox(width: 6),
                const Icon(Icons.copy_rounded, size: 14, color: muted),
              ]),
            ),
          ],
          const SizedBox(height: 10),
          GestureDetector(
            onTap: changePhoto,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              decoration: BoxDecoration(color: const Color(0x1F2D2563), borderRadius: BorderRadius.circular(16)),
              child: busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: navy))
                  : const Text('تغيير الصورة الشخصية', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: navy)),
            ),
          ),
          if(token.isNotEmpty) Wrap(alignment:WrapAlignment.center,spacing:8,children:[TextButton.icon(onPressed:()=>exportCard(context,{...d.me,'tok':token},d,share:false),icon:const Icon(Icons.download_outlined),label:const Text('حفظ كصورة')),TextButton.icon(onPressed:()=>exportCard(context,{...d.me,'tok':token},d,share:true),icon:const Icon(Icons.share_outlined),label:const Text('مشاركة'))]),
          if (d.isAdm) ...[const SizedBox(height: 8), Tag(d.roleLabel(d.me, stage: false) == 'عضو' ? '' : (d.me['r'] == 'stage' ? (d.me['g'] == 'f' ? 'شفتان' : 'القائد') : d.roleLabel(d.me)))],
        ]),
      ),
      if (d.isAdm) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment(-.6, -1), end: Alignment(.6, 1), colors: [Color(0xFF4A3D99), navy]), borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x382D2563), blurRadius: 30, offset: Offset(0, 14))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(14)), child: const Text('★', style: TextStyle(fontSize: 17, color: Colors.white))),
              const SizedBox(width: 11),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.roleLabel(d.me), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                Text(d.isSuper ? 'تدير كل المراحل والأدمنز' : 'عندك صلاحية النشر وإدارة الأعضاء', style: const TextStyle(fontSize: 12, color: Color(0xFFCFC9EE))),
              ])),
            ]),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DashPage(d))),
              child: Container(height: 56, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)), child: const Text('فتح الداشبورد', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: navy))),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 14),
      GestureDetector(
        onTap: checkUpdate,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0xD9FFFFFF), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x1A2D2563), width: 1.5)),
          child: Text(checking ? 'بنفحص...' : 'فحص التحديثات (النسخة $appVersion)', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: navy)),
        ),
      ),
      const SizedBox(height: 10),
      GestureDetector(
        onTap: widget.onLogout,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0xD9FFFFFF), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x1A2D2563), width: 1.5)),
          child: const Text('تسجيل خروج', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: navy)),
        ),
      ),
    ]);
  }
}

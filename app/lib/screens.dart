import 'package:flutter/material.dart';
import 'data.dart';
import 'main.dart' show navy, ink, muted;

BoxDecoration cardDeco() => BoxDecoration(
      color: const Color(0xC7FFFFFF),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xE6FFFFFF)),
      boxShadow: const [BoxShadow(color: Color(0x1A785A1E), blurRadius: 26, offset: Offset(0, 10))],
    );

class Tag extends StatelessWidget {
  final String text; final bool adm;
  const Tag(this.text, {super.key, this.adm = false});
  @override
  Widget build(BuildContext c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: adm ? const Color(0x1AC9A24A) : const Color(0x142D2563), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: adm ? const Color(0xFF8A6B1F) : navy)),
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
              Text(p.by.isEmpty ? 'قادة المجموعة' : p.by, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: navy)),
              const SizedBox(height: 3),
              Row(children: [
                Text(ago(p.ts), style: const TextStyle(fontSize: 11, color: muted)),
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
          Text(p.body, style: const TextStyle(fontSize: 13, color: ink, height: 1.7)),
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

class LibTile extends StatelessWidget {
  final LibItem l;
  const LibTile(this.l, {super.key});
  @override
  Widget build(BuildContext c) {
    final isPdf = l.kind == 'pdf', isVid = l.kind == 'video';
    return Container(
      decoration: cardDeco(),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: Container(
            color: const Color(0x0F2D2563),
            alignment: Alignment.center,
            child: l.poster.isNotEmpty
                ? Image.network(l.poster, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(isPdf ? Icons.picture_as_pdf_outlined : isVid ? Icons.play_circle_outline : Icons.graphic_eq, size: 34, color: navy))
                : Icon(isPdf ? Icons.picture_as_pdf_outlined : isVid ? Icons.play_circle_outline : Icons.graphic_eq, size: 34, color: navy),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: navy, height: 1.4)),
            const SizedBox(height: 4),
            Text('${isPdf ? 'PDF' : isVid ? 'فيديو' : 'صوت'} · ${l.size}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: muted)),
          ]),
        ),
      ]),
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
        child: Text(text, style: const TextStyle(fontSize: 12.5, color: muted)),
      );
}

class HomeTab extends StatelessWidget {
  final AppData d; final void Function(int) goTab;
  const HomeTab(this.d, this.goTab, {super.key});
  @override
  Widget build(BuildContext c) {
    final pinned = d.posts.where((p) => p.pin == 1).toList();
    final pl = d.library.where((l) => l.pin == 1 && l.kind != 'audio').toList();
    return ListView(padding: EdgeInsets.zero, children: [
      SectionTitle('الأخبار', onMore: () => goTab(1)),
      if (pinned.isEmpty) const Empty('مفيش أخبار مثبّتة') else ...pinned.map((p) => NewsCard(p, d.stageLabel(p.stage))),
      SectionTitle('المكتبة', onMore: () => goTab(2)),
      if (pl.isEmpty)
        const Empty('مفيش ملفات مثبّتة')
      else
        GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .92, children: pl.map((l) => LibTile(l)).toList()),
    ]);
  }
}

class NewsTab extends StatelessWidget {
  final AppData d;
  const NewsTab(this.d, {super.key});
  @override
  Widget build(BuildContext c) {
    final all = d.posts;
    return ListView(padding: EdgeInsets.zero, children: [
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
    return ListView(padding: EdgeInsets.zero, children: [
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
                child: Text(ch[1], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: f == ch[0] ? Colors.white : navy)),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 14),
      if (rest.isNotEmpty)
        GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .92, children: rest.map((l) => LibTile(l)).toList()),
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
                  Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: navy)),
                  Text('صوت · ${l.dur}', style: const TextStyle(fontSize: 10.5, color: muted)),
                ])),
              ]),
            )),
      ],
      if (rest.isEmpty && audio.isEmpty) const Empty('مفيش حاجة هنا لسه'),
    ]);
  }
}

class ProfileTab extends StatelessWidget {
  final AppData d; final VoidCallback onLogout;
  const ProfileTab(this.d, this.onLogout, {super.key});
  @override
  Widget build(BuildContext c) {
    final n = (d.me['n'] ?? '') as String;
    final code = (d.me['code'] ?? '') as String;
    final photo = (d.me['photo'] ?? '') as String;
    return ListView(padding: EdgeInsets.zero, children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: cardDeco(),
        child: Column(children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: navy,
            backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
            child: photo.isEmpty ? Text(n.isEmpty ? '' : n.characters.first, style: const TextStyle(fontSize: 28, color: Colors.white, fontWeight: FontWeight.w800)) : null,
          ),
          const SizedBox(height: 12),
          Text(n, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy)),
          const SizedBox(height: 6),
          Tag('مرحلة ${d.stageLabel(d.stageKey)}'),
          if (code.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(code, style: const TextStyle(fontSize: 12.5, color: muted, letterSpacing: 1)),
          ],
        ]),
      ),
      const SizedBox(height: 14),
      GestureDetector(
        onTap: onLogout,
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

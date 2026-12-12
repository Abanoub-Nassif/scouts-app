import 'media_grid.dart';
import 'net_img.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'video_page.dart';
import 'site_sheet.dart';
import 'downloads.dart';
import 'covers.dart';
import 'reader_page.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show ImageFilter, FontFeature;
import 'card_export.dart';
import 'crop.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'photo.dart';
import 'dash.dart' show DashPage;
import 'qr.dart' show cardQrData;
import 'package:qr_flutter/qr_flutter.dart';
import 'data.dart';
import 'main.dart' show navy, muted, appToast, PageScroll, TapScale, PriBtn, saveSess, MadeBy;
import 'site_tokens.dart';
import 'audio_page.dart';
import 'update_dialog.dart';
import 'image_viewer.dart';

/// site .card / .post / .lit surface: light = white 78% + soft warm shadow; dark = glass gradient + hairline + inset highlight (no blur, like the site)
BoxDecoration cardDeco([BuildContext? c, double r = 22]) {
  final dark = c != null && Site.of(c).dark;
  if (dark) {
    return BoxDecoration(
      gradient: const LinearGradient(begin: Alignment(-0.42, -1), end: Alignment(0.42, 1), colors: [Color(0x13FFFFFF), Color(0x06FFFFFF)]),
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: const Color(0x14FFFFFF)),
      boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 34, offset: Offset(0, 14))],
    );
  }
  return BoxDecoration(
    color: const Color(0xC7FFFFFF),
    borderRadius: BorderRadius.circular(r),
    border: Border.all(color: const Color(0xE6FFFFFF)),
    boxShadow: const [BoxShadow(color: Color(0x1A785A1E), blurRadius: 26, offset: Offset(0, 10))],
  );
}

bool isNewer(String a, String b) {
  List<int> parse(String v) => RegExp(r'\d+').allMatches(v.split(RegExp(r'[-+]'))[0]).map((m) => int.parse(m.group(0)!)).toList();
  final x = parse(a), y = parse(b);
  for (var i = 0; i < 3; i++) {
    final p = i < x.length ? x[i] : 0, q = i < y.length ? y[i] : 0;
    if (p != q) return p > q;
  }
  return false;
}

/// site .tag: 12px pill (dark: violet tint + hairline); gold variant for admin news
class Tag extends StatelessWidget {
  final String text; final bool adm;
  const Tag(this.text, {super.key, this.adm = false});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final bg = adm ? (t.dark ? const Color(0x29C9A24A) : const Color(0x33C9A24A)) : (t.dark ? const Color(0x298B7DFF) : const Color(0x142D2563));
    final fg = adm ? (t.dark ? const Color(0xFFE3C677) : const Color(0xFF8A6A1F)) : (t.dark ? const Color(0xFFC9C2FF) : t.navy);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999), border: !adm && t.dark ? Border.all(color: const Color(0x478B7DFF)) : null),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg, height: 1.5)),
    );
  }
}

/// site .aud: audience label under the author name (plain bold text in light, pill in dark, gold pill for admin news)
class Aud extends StatelessWidget {
  final String text; final bool adm;
  const Aud(this.text, {super.key, this.adm = false});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    if (adm) {
      return Container(
        padding: EdgeInsets.symmetric(horizontal: t.dark ? 9 : 8, vertical: 2),
        decoration: BoxDecoration(color: t.dark ? const Color(0x29C9A24A) : const Color(0x33C9A24A), borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: t.dark ? const Color(0xFFE3C677) : const Color(0xFF8A6A1F), height: 1.6)),
      );
    }
    if (t.dark) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(color: const Color(0x298B7DFF), borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFC9C2FF), height: 1.6)),
      );
    }
    return Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: t.muted, height: 1.6));
  }
}

/// site .avatar.pav (post author): 36px gradient circle with the first letter
class PostAvatar extends StatelessWidget {
  final String ini;
  const PostAvatar(this.ini, {super.key});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    return Container(
      width: 36, height: 36, alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: t.priGrad, boxShadow: null),
      child: Text(ini, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
    );
  }
}

class NewsCard extends StatelessWidget {
  final Post p; final String stageName;
  final bool full;
  const NewsCard(this.p, this.stageName, {super.key, this.full = false});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final ini = p.by.trim().isEmpty ? 'ق' : p.by.trim().characters.first;
    final card = Container(
      margin: full ? EdgeInsets.zero : const EdgeInsets.only(bottom: 12),
      padding: full ? const EdgeInsets.fromLTRB(15, 14, 15, 14) : const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      decoration: cardDeco(c),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          PostAvatar(ini),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.by.isEmpty ? 'قادة المجموعة' : p.by, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: t.heading, height: 1.5)),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
                Text('${ago(p.ts)} ·', style: TextStyle(fontSize: 13, color: t.muted, height: 1.6)),
                Aud(p.adm == 1 ? 'أخبار الأدمنز' : stageName, adm: p.adm == 1),
              ]),
            ]),
          ),
        ]),
        if (p.title.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(p.title, style: TextStyle(fontSize: full ? 19 : 15, fontWeight: full ? FontWeight.w800 : FontWeight.w700, color: t.heading, height: full ? 1.55 : 1.5)),
        ],
        if (p.body.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(p.body, maxLines: full ? null : 4, overflow: full ? null : TextOverflow.ellipsis, style: TextStyle(fontSize: full ? 15.5 : 13, color: t.ink, height: full ? 1.95 : 1.85)),
        ],
        if (p.media.any((m) => !m.isVideo)) ...[
          const SizedBox(height: 10),
          Builder(builder: (c2) {
            final imgs = p.media.where((x) => !x.isVideo).toList();
            return MediaGrid(
              urls: [for (final m in imgs) full ? m.src : m.thumbUrl],
              stack: full,
              placeholder: t.dark ? const Color(0xFF141031) : const Color(0x142D2563),
              onTap: full ? (i) => ImageViewer.open(c, imgs.map((x) => x.src).toList(), i, 'post') : null,
            );
          }),
        ],
        for (final m in p.media.where((x) => x.isVideo)) ...[
          const SizedBox(height: 10),
          // the card looks the same; tapping it opens the player, which streams the 720p copy
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: m.src.isEmpty
                ? null
                : () => Navigator.of(c).push(PageRouteBuilder(
                      transitionDuration: M.sheet,
                      pageBuilder: (_, __, ___) => VideoPage(
                        LibItem(id: 'post-${p.id}', title: p.title, kind: 'video', url: m.src, poster: m.posterUrl,
                            url720: m.url720, w: m.w, h: m.h, no720: m.no720, dur: m.dur),
                        autoStart: true,
                      ),
                      transitionsBuilder: (_, a, __, ch) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: M.ease), child: ch),
                    )),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(alignment: Alignment.center, children: [
                Container(height: 170, width: double.infinity, color: const Color(0xFF141031),
                    child: m.posterUrl.isEmpty ? null : NetImg(m.posterUrl, fit: BoxFit.cover, error: const SizedBox.shrink())),
                const Icon(Icons.play_circle_outline, size: 44, color: Colors.white),
              ]),
            ),
          ),
        ],
      ]),
    );
    if (full) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(c).push(PageRouteBuilder(
        transitionDuration: M.sheet,
        pageBuilder: (_, __, ___) => PostPage(p, stageName),
        transitionsBuilder: (_, a, __, ch) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: M.ease), child: ch),
      )),
      child: card,
    );
  }
}

/// site #pg-post: back button + title bar, then the full post (.pf styles)
class PostPage extends StatelessWidget {
  final Post p; final String stageName;
  const PostPage(this.p, this.stageName, {super.key});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(children: [
        ClipRRect(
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
                        decoration: BoxDecoration(shape: BoxShape.circle, color: t.dark ? const Color(0x12FFFFFF) : const Color(0xBFFFFFFF), border: Border.all(color: t.dark ? const Color(0x1AFFFFFF) : const Color(0x1F2D2563))),
                        child: Icon(Icons.arrow_forward, size: 20, color: t.dark ? const Color(0xFFD4CFFF) : t.navy),
                      ),
                    ),
                    Expanded(child: Center(child: Text('منشور', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: t.heading)))),
                    const SizedBox(width: 40),
                  ]),
                ),
              ),
            ),
          ),
        ),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(M.padX, 24, M.padX, 40), child: NewsCard(p, stageName, full: true))),
      ]),
    );
  }
}

/// Two-column grid (site .lgrid: gap 14/12), tile height follows the tile width and the user's text size.
class LibGrid extends StatelessWidget {
  final List<LibItem> items;
  const LibGrid(this.items, {super.key});
  @override
  Widget build(BuildContext c) => LayoutBuilder(builder: (ctx, bc) {
        final rows = <Widget>[];
        for (var i = 0; i < items.length; i += 2) {
          if (i > 0) rows.add(const SizedBox(height: 14));
          rows.add(IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: LibTile(items[i])),
            const SizedBox(width: 12),
            Expanded(child: i + 1 < items.length ? LibTile(items[i + 1]) : const SizedBox()),
          ])));
        }
        return Column(children: rows);
      });
}

/// opens the real file in whatever app the phone uses, so a tap always does something
Future<void> openItem(LibItem l) async {
  if (l.url.isEmpty) return;
  try { await launchUrl(Uri.parse(l.url), mode: LaunchMode.externalApplication); } catch (_) {}
}

/// every kind plays inside the app: the browser showed a black box for a clip and left the
/// site for audio. Only a PDF without a reader falls back to the browser.
void openLib(BuildContext c, LibItem l, {String stageName = ''}) {
  if (l.url.isEmpty) return;
  Widget? page;
  if (l.kind == 'video') page = VideoPage(l);
  else if (l.kind == 'audio') page = AudioPage(l, stageName);
  else if (l.kind == 'pdf') page = ReaderPage(l);
  if (page == null) { openItem(l); return; }
  Navigator.of(c).push(PageRouteBuilder(transitionDuration: M.sheet, pageBuilder: (_, __, ___) => page!, transitionsBuilder: (_, a, __, ch) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: M.ease), child: ch)));
}

const _covGradsDark = [
  [Color(0xFF2A2160), Color(0xFF14102F)],
  [Color(0xFF4D3A1C), Color(0xFF1E150A)],
  [Color(0xFF1F3A4D), Color(0xFF0E1C2A)],
  [Color(0xFF4A2A52), Color(0xFF1B0F26)],
];
const _covGrads = [
  [Color(0xFF4A3D99), Color(0xFF2D2563)],
  [Color(0xFFD9B25A), Color(0xFFA97F2A)],
  [Color(0xFF2F7F86), Color(0xFF1D4E63)],
  [Color(0xFFC4566A), Color(0xFF7D2F55)],
];

/// site .lit tile: 5:4 gradient cover (.cv) with badge, play/wave and duration, title 12.5 + meta; dark wraps it in a glass card
class LibTile extends StatelessWidget {
  final LibItem l;
  const LibTile(this.l, {super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(listenable: downloads, builder: (c, _) => _build(c));

  Widget _build(BuildContext c) {
    final t = Site.of(c);
    final isPdf = l.kind == 'pdf', isVid = l.kind == 'video';
    final col = (t.dark ? _covGradsDark : _covGrads)[l.col];
    final badge = isPdf ? 'PDF${l.pages > 0 ? ' · ${l.pages} صفحة' : ''}' : isVid ? 'فيديو' : 'صوت';
    Widget badgeW(String s, {bool start = true}) => Positioned(
          top: start ? 9 : null, bottom: start ? null : 9,
          left: start ? null : 9, right: start ? 9 : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: () {
              final box = Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: start ? 3 : 2),
                color: Color(start ? 0x57000000 : 0x8C000000),
                child: Text(s, style: TextStyle(fontSize: start ? 9.5 : 10.5, fontWeight: start ? FontWeight.w800 : FontWeight.w700, color: Colors.white, height: 1.5)),
              );
              // site: .bd blur(4px); .dur has none
              return start ? BackdropFilter(filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4), child: box) : box;
            }(),
          ),
        );
    final cover = AspectRatio(
      aspectRatio: 5 / 4,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(begin: const Alignment(-.57, -1), end: const Alignment(.57, 1), colors: col),
          boxShadow: const [BoxShadow(color: Color(0x292D2563), blurRadius: 22, offset: Offset(0, 10))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(alignment: Alignment.center, children: [
          if (l.poster.isNotEmpty) Positioned.fill(child: NetImg(l.poster, fit: BoxFit.cover, error: const SizedBox.shrink())),
          if (isVid)
            Container(
              width: 46, height: 46, alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xEDFFFFFF), boxShadow: [BoxShadow(color: Color(0x47000000), blurRadius: 18, offset: Offset(0, 8))]),
              child: Padding(padding: const EdgeInsets.only(left: 2), child: Icon(Icons.play_arrow_rounded, size: 26, color: t.navy)),
            )
          else if (!isPdf)
            Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
              for (final h in const [14.0, 26.0, 38.0, 22.0, 32.0, 18.0, 28.0, 12.0])
                Container(width: 4, height: h, margin: const EdgeInsets.symmetric(horizontal: 1.5), decoration: BoxDecoration(color: const Color(0xE6FFFFFF), borderRadius: BorderRadius.circular(3))),
            ])
          else
            ListenableBuilder(listenable: covers, builder: (_, __) { covers.want([l]); return PdfPage(cover: covers.of(l.id)); }),
          badgeW(badge),
          if (l.dur.isNotEmpty) badgeW(l.dur, start: false),
          if (!downloads.ready || downloads.has(l.id))
            PositionedDirectional(
              bottom: 9, start: 9,
              child: Opacity(
                opacity: downloads.ready ? 1 : .6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0xEB1E8C5A), borderRadius: BorderRadius.circular(7)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (downloads.ready) ...[const Icon(Icons.check_rounded, size: 11, color: Colors.white), const SizedBox(width: 3)],
                    Text(downloads.ready ? 'محمّل' : '…', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white, height: 1.5)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
    final kindName = isPdf ? 'PDF' : isVid ? 'فيديو' : 'صوت';
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(3, 8, 3, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (prettyLibTitle(l).isNotEmpty) Text(prettyLibTitle(l), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: t.heading, height: 1.5)),
        const SizedBox(height: 3),
        Text('$kindName${l.size.isEmpty ? '' : ' · ${l.size}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: t.muted, height: 1.6)),
      ]),
    );
    return TapScale(
      scale: .97,
      onTap: () => openLib(c, l),
      child: Container(
        padding: t.dark ? const EdgeInsets.fromLTRB(8, 8, 8, 4) : EdgeInsets.zero,
        decoration: t.dark ? cardDeco(c, 20) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [cover, body]),
      ),
    );
  }
}

/// site .pp: white page mock, 42% wide, 3:4, rotated -3deg
class PdfPage extends StatelessWidget {
  final ui.Image? cover;
  const PdfPage({super.key, this.cover});
  @override
  Widget build(BuildContext c) => LayoutBuilder(builder: (_, bc) {
        final dk = Site.of(c).dark;
        final w = bc.maxWidth * .42, h = w * 4 / 3, px = w * .09;
        Widget u(double f) => Align(alignment: AlignmentDirectional.centerStart, child: FractionallySizedBox(widthFactor: f, child: Container(height: 4, decoration: BoxDecoration(color: dk ? const Color(0x47FFFFFF) : const Color(0xFFD9DDEA), borderRadius: BorderRadius.circular(2)))));
        return Transform.rotate(
          angle: -3 * 3.14159265 / 180,
          child: Container(
            width: w, height: h,
            padding: cover != null ? EdgeInsets.zero : EdgeInsets.fromLTRB(px, px, px, 0),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: dk && cover == null ? const Color(0x1AFFFFFF) : Colors.white, borderRadius: BorderRadius.circular(5), border: dk ? Border.all(color: const Color(0x1AFFFFFF)) : null, boxShadow: dk ? null : const [BoxShadow(color: Color(0x47000000), blurRadius: 16, offset: Offset(0, 8))]),
            child: cover != null
                ? RawImage(image: cover, fit: BoxFit.cover, alignment: Alignment.topCenter)
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(height: (h - px) * .2, decoration: BoxDecoration(color: dk ? const Color(0x47FFFFFF) : const Color(0xFF2D2563), borderRadius: BorderRadius.circular(3))),
              const SizedBox(height: 5), u(1), const SizedBox(height: 5), u(.7), const SizedBox(height: 5), u(1), const SizedBox(height: 5), u(.55),
            ]),
          ),
        );
      });
}

/// site .sec-title + .more: 15px w800 heading, 32px round button with a 16px chevron
class SectionTitle extends StatelessWidget {
  final String text; final VoidCallback? onMore;
  const SectionTitle(this.text, {super.key, this.onMore});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 10, 0, 12),
      child: Row(children: [
        Text(text, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: t.heading, height: 1.5)),
        const Spacer(),
        if (onMore != null)
          TapScale(
            scale: .88,
            onTap: onMore,
            child: Container(
              width: 32, height: 32, alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t.dark ? const Color(0x12FFFFFF) : const Color(0xBFFFFFFF),
                border: Border.all(color: t.dark ? const Color(0x1AFFFFFF) : const Color(0x1F2D2563)),
                boxShadow: t.dark ? null : const [BoxShadow(color: Color(0x142D2563), blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: Icon(Icons.chevron_left, size: 18, color: t.dark ? const Color(0xFFD4CFFF) : t.navy),
            ),
          ),
      ]),
    );
  }
}

class Empty extends StatelessWidget {
  final String text;
  final IconData icon;
  const Empty(this.text, {this.icon = Icons.inbox_rounded, super.key});
  @override
  Widget build(BuildContext c) => Container(
        padding: const EdgeInsets.symmetric(vertical: 24),
        alignment: Alignment.center,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 34, weight: 200, color: Site.of(c).muted.withOpacity(0.4)),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: Site.of(c).muted)),
        ]),
      );
}

/// the empty state of a whole tab: a quiet icon over the line, both centred in the space left
class EmptyFill extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyFill(this.text, {this.icon = Icons.inbox_rounded, super.key});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 46, weight: 200, color: t.muted.withOpacity(0.4)),
      const SizedBox(height: 10),
      Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, color: t.muted)),
    ]);
  }
}

class HomeTab extends StatelessWidget {
  final AppData d; final void Function(int) goTab;
  const HomeTab(this.d, this.goTab, {super.key});
  @override
  Widget build(BuildContext c) {
    final pinned = d.posts.where((p) => p.pin == 1).toList();
    final pl = d.library.where((l) => l.pin == 1 && l.kind != 'audio').toList();
    final pa = d.library.where((l) => l.pin == 1 && l.kind == 'audio').toList();
    final nothing = pinned.isEmpty && pl.isEmpty && pa.isEmpty;
    return PageScroll(padX: M.padX, fill: nothing ? const EmptyFill('مفيش حاجة مثبّتة لسه', icon: Icons.push_pin_outlined) : null, children: [
      const SizedBox(height: 22),
      Align(alignment: AlignmentDirectional.centerStart, child: Tag('مرحلة ${d.stageLabel(d.stageKey)}')),
      const SizedBox(height: 6),
      if (pinned.isNotEmpty) ...[
        SectionTitle('الأخبار', onMore: () => goTab(1)),
        ...pinned.map((p) => NewsCard(p, d.stageLabel(p.stage))),
      ],
      if (pl.isNotEmpty || pa.isNotEmpty) SectionTitle('المكتبة', onMore: () => goTab(2)),
      if (pl.isNotEmpty) LibGrid(pl),
      for (final l in pa) Padding(padding: const EdgeInsets.only(top: 12), child: AudioMini(l, d.stageLabel(l.stage))),
    ]);
  }
}

class NewsTab extends StatelessWidget {
  final AppData d;
  const NewsTab(this.d, {super.key});
  @override
  Widget build(BuildContext c) {
    final all = d.posts;
    return PageScroll(padX: M.padX, fill: all.isEmpty ? const EmptyFill('مفيش أخبار لسه', icon: Icons.article_outlined) : null, children: [
      const SizedBox(height: 24),
      if (all.isNotEmpty) ...all.map((p) => NewsCard(p, d.stageLabel(p.stage))),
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
  static const chips = [['all', 'الكل'], ['pdf', 'ملفات PDF'], ['video', 'فيديو'], ['audio', 'صوت'], ['dl', 'المحمّل']];
  static const _typeIcon = {
    'all': Icons.auto_stories_outlined,
    'pdf': Icons.description_outlined,
    'video': Icons.videocam_outlined,
    'audio': Icons.mic_none_rounded,
    'dl': Icons.download_outlined,
  };
  /// the site's .libfilter: one button that opens the five types in a sheet, so they
  /// never sit next to each other on the page. The value it sets is the same f the
  /// chips set before, so the filtering below is untouched.
  Widget _libFilterBtn(SiteTheme t) {
    final on = f != 'all';
    return GestureDetector(
      onTap: () => _openTypeSheet(t),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: t.dark ? (on ? const Color(0xFF221C3D) : const Color(0xFF171328)) : (on ? const Color(0x142D2563) : const Color(0xB8FFFFFF)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.dark ? (on ? const Color(0xFF4C4272) : const Color(0xFF363052)) : (on ? const Color(0x382D2563) : t.line)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.tune_rounded, size: 18, color: t.dark ? const Color(0xFFC1B5FF) : t.navy2),
          const SizedBox(width: 8),
          Text('نوع المحتوى', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: t.dark ? const Color(0xFFEFE9FF) : t.navy)),
        ]),
      ),
    );
  }

  Future<void> _openTypeSheet(SiteTheme t) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: t.dark ? const Color(0x99030208) : const Color(0x73221630),
      builder: (c) => LibTypeSheet(current: f, onPick: (k) => Navigator.of(c).pop(k)),
    );
    if (picked != null && mounted && picked != f) setState(() => f = picked);
  }

  @override
  Widget build(BuildContext c) {
    final items = widget.d.library;
    final t = Site.of(c);
    final shown = f == 'all' ? items : f == 'dl' ? (downloads.ready ? items.where((l) => downloads.has(l.id)).toList() : <LibItem>[]) : items.where((l) => l.kind == f).toList();
    final audio = shown.where((l) => l.kind == 'audio').toList();
    final rest = shown.where((l) => l.kind != 'audio').toList();
    return ListenableBuilder(listenable: downloads, builder: (c, _) => PageScroll(padX: M.padX, fill: (rest.isEmpty && audio.isEmpty) ? (f == 'video' ? const EmptyFill('مفيش فيديوهات لسه', icon: Icons.videocam_outlined) : f == 'audio' ? const EmptyFill('مفيش صوتيات لسه', icon: Icons.mic_none_rounded) : f == 'pdf' ? const EmptyFill('مفيش ملفات لسه', icon: Icons.description_outlined) : f == 'dl' ? const EmptyFill('لسه محمّلتش حاجة', icon: Icons.download_outlined) : const EmptyFill('المكتبة فاضية لسه', icon: Icons.auto_stories_outlined)) : null, children: [
      const SizedBox(height: 24),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Align(alignment: AlignmentDirectional.centerStart, child: _libFilterBtn(t)),
      ),
      const SizedBox(height: 14),
      if (rest.isNotEmpty)
        LibGrid(rest),
      if (audio.isNotEmpty) ...[
        const SizedBox(height: 14),
        ...audio.map((l) => Padding(padding: const EdgeInsets.only(bottom: 12), child: AudioMini(l, widget.d.stageLabel(l.stage)))),
      ],
    ]));
  }
}

/// the site's .lsheet: the library's five types in one panel from the bottom, a check on
/// the active one, rounded top corners, and the handle given air above it.
class LibTypeSheet extends StatelessWidget {
  final String current;
  final ValueChanged<String> onPick;
  const LibTypeSheet({super.key, required this.current, required this.onPick});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    return Container(
      decoration: BoxDecoration(
        color: t.dark ? null : const Color(0xFFFFFDF8),
        gradient: t.dark ? const LinearGradient(begin: Alignment(-.36, -1), end: Alignment(.36, 1), colors: [Color(0xFF17142F), Color(0xFF0D0B20)]) : null,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(27)),
        border: t.dark ? Border.all(color: const Color(0xFF463E62)) : Border(top: BorderSide(color: t.line)),
        boxShadow: [BoxShadow(color: t.dark ? const Color(0x8C000000) : const Color(0x33120C28), blurRadius: 44, offset: const Offset(0, -18))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Container(width: 35, height: 4, decoration: BoxDecoration(color: t.dark ? const Color(0xFF75688F) : const Color(0x382D2563), borderRadius: BorderRadius.circular(10)))),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: Text('نوع المحتوى', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: t.heading, height: 1.5))),
              CloseDot(() => Navigator.of(c).maybePop()),
            ]),
            const SizedBox(height: 6),
            for (final ch in _LibraryTabState.chips) _row(t, ch[0], ch[1]),
          ]),
        ),
      ),
    );
  }

  Widget _row(SiteTheme t, String k, String label) {
    final on = current == k;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onPick(k),
      child: Container(
        height: 50,
        margin: const EdgeInsets.only(bottom: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: on ? (t.dark ? const Color(0xFF29204B) : const Color(0x142D2563)) : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(_LibraryTabState._typeIcon[k], size: 20, color: t.navy2),
          const SizedBox(width: 11),
          Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: on ? (t.dark ? Colors.white : t.navy) : t.ink)),
          const Spacer(),
          Opacity(opacity: on ? 1 : 0, child: Icon(Icons.check_rounded, size: 18, color: t.navy2)),
        ]),
      ),
    );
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
    final ok = RegExp(r'^[A-Za-z0-9]{24}(?:[A-Za-z0-9]{2})?$');
    if (ok.hasMatch(own)) { if (mounted) setState(() { token = own; tokenLoading = false; }); return; }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    // the saved card shows on the first frame; a fresh read below only replaces it if different
    try {
      final c = (await SharedPreferences.getInstance()).getString('sess_tok');
      if (c != null && uid != null && c.startsWith('$uid|') && ok.hasMatch(c.substring(uid.length + 1)) && mounted) {
        setState(() { token = c.substring(uid.length + 1); tokenLoading = false; });
      }
    } catch (_) {}
    try {
      if (uid != null) {
        final q = await FirebaseFirestore.instance.collection('qr').where('uid', isEqualTo: uid).limit(1).get();
        if (q.docs.isNotEmpty && mounted) {
          token = q.docs.first.id;
          if (ok.hasMatch(token)) { try { (await SharedPreferences.getInstance()).setString('sess_tok', '$uid|$token'); } catch (_) {} }
        }
      }
    } catch (_) {}
    if (mounted) setState(() => tokenLoading = false);
  }

  /// Looks at the latest GitHub Release of the app; the APK itself is opened in the browser
  /// and its SHA-256 (from the release) is shown so it can be compared after download.
  String appVersion = '';
  Future<void> checkUpdate() async {
    if (checking) return;
    if (UpdateDialog.resumeIfActive(context)) return;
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
        if (ver.isEmpty || url.isEmpty || !isNewer(ver, cur)) { appToast(context, 'إنت على آخر نسخة'); }
        else if (!url.startsWith('https://github.com/Abanoub-Nassif/scouts-app/releases/')) { appToast(context, 'مقدرتش أفحص دلوقتي', true); }
        else {
          final bytes = int.tryParse('${uni['bytes'] ?? ''}') ?? 0;
          await showSiteDialog<void>(context: context, builder: (c) => AlertDialog(
            title: Text('نسخة جديدة $ver'),
            content: Text('النسخة الحالية $cur.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c), child: const Text('بعدين')),
              TextButton(onPressed: () { Navigator.pop(c); UpdateDialog.show(context, version: ver, url: url, sha256: sha, bytes: bytes); }, child: const Text('نزّل')),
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
    final demoSheet = Uri.base.queryParameters['sheet'];
    if (widget.d.demo && demoSheet != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 600));
        if (!mounted) return;
        if (demoSheet == 'card') exportCard(context, {...widget.d.me}, widget.d, share: false);
        else if (demoSheet == 'crop') demoCrop(context);
        else if (demoSheet == 'audio') Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AudioPage(LibItem(id: 'l2', title: 'ترنيمة المعسكر', kind: 'audio', dur: '0:30', size: '4 MB', url: Uri.base.resolve('test.wav').toString()), 'الكل')));
        else if (demoSheet == 'dash') Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DashPage(widget.d, previewMembers: const [{'uid': 'u1', 'n': 'مارمينا نصيف', 'r': 'owner', 'code': 'owner', 'bd': '1998-01-01', 'phone': '01000000000'}, {'uid': 'a2', 'n': 'كيرلس سمير', 'r': 'stage', 's': 'a', 'code': 'a2', 'bd': '1999-05-05', 'phone': '01000000001'}, {'uid': 'm1', 'n': 'بيشوي عادل', 's': 'm', 'bd': '2009-01-19', 'code': 'm3', 'phone': ''}, {'uid': 'm2', 'n': 'مريم جورج', 's': 'k', 'bd': '2012-06-11', 'code': 'm2', 'phone': '01212345678'}, {'uid': 'm3', 'n': 'يوسف مينا', 's': 'a', 'bd': '2015-03-02', 'code': 'm1', 'phone': ''}], initialTab: int.tryParse(Uri.base.queryParameters['dtab'] ?? '') ?? 0)));
        else if (demoSheet == 'videop') Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VideoPage(LibItem(id: 'l3', title: 'فيديو العقد والحبال', kind: 'video', size: '3.8 MB', dur: '0:40', col: 3, url: Uri.base.resolve('test.mp4').toString()), autoStart: true)));
        else if (demoSheet == 'video') Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VideoPage(LibItem(id: 'l3', title: 'فيديو العقد والحبال', kind: 'video', size: '38 MB', dur: '5:40', col: 3))));
        else if (demoSheet == 'reader') Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReaderPage(LibItem(id: 'l1', title: 'دليل الإسعافات الأولية', kind: 'pdf', url: Uri.base.resolve('test.pdf').toString()))));
        else if (demoSheet == 'mgrid') {
          final n = int.tryParse(Uri.base.queryParameters['n'] ?? '3') ?? 3;
          final names = ['m0.jpg', 'm1.jpg', 'm2.jpg', 'm3.jpg', 'm4.jpg', 'm0.jpg', 'm1.jpg', 'm2.jpg'];
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PostPage(Post(id: 'pg', title: 'صور المعسكر', by: 'قائد', ts: DateTime.now().millisecondsSinceEpoch, media: [for (var i = 0; i < n; i++) Media('img', Uri.base.resolve(names[i]).toString())]), 'كل المراحل')));
        }
        else if (demoSheet == 'imgv') ImageViewer.open(context, [Uri.base.resolve('img1.png').toString(), Uri.base.resolve('img2.png').toString()], 0, 'post');
        else if (demoSheet == 'postfull') Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PostPage(widget.d.posts.firstWhere((x) => x.id == 'p2'), 'كل المراحل')));
        else if (demoSheet != null && demoSheet.startsWith('upd-')) UpdateDialog.demoShow(context, demoSheet.substring(4));
        else if (demoSheet == 'update') showSiteDialog<void>(context: context, builder: (c) => AlertDialog(
            title: const Text('نسخة جديدة 1.2.0'), content: const Text('اتنزّلها وثبّتها فوق القديمة.'),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('بعدين')), TextButton(onPressed: () => Navigator.pop(c), child: const Text('نزّل'))]));
      });
    }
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
        saveSess(uid, widget.d.me); // keep the saved session in step, so a relaunch/update never shows the old photo
        toast('اتحفظت صورتك');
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
    toast('اتنسخ');
  }

  @override
  Widget build(BuildContext c) {
    final d = widget.d;
    final code = (d.me['code'] ?? '') as String;
    /* an admin's own card is identity only, exactly like the card the dashboard shows */
    final cardData = cardQrData({'n': d.me['n'] ?? '', 'code': code.isNotEmpty ? code : (d.me['i'] ?? ''), 'r': d.me['r'] ?? '', 'tok': token});
    final t = Site.of(c);
    final navyT = t.dark ? const Color(0xFFD4CFFF) : navy;
    return PageScroll(padX: M.padX, footer: const MadeBy(), children: [
      const SizedBox(height: 24),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: t.dark
              ? const LinearGradient(begin: Alignment(-.35, -1), end: Alignment(.35, 1), colors: [Color(0x1AFFFFFF), Color(0x14C9A24A)])
              : const LinearGradient(begin: Alignment(-.35, -1), end: Alignment(.35, 1), colors: [Colors.white, Color(0xFFFBF1DA)]),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: t.dark ? const Color(0x52D8B45C) : const Color(0x59B98A3E)),
          boxShadow: t.dark ? const [BoxShadow(color: Color(0x80000000), blurRadius: 34, offset: Offset(0, 14))] : const [BoxShadow(color: Color(0x29785A1E), blurRadius: 30, offset: Offset(0, 14))],
        ),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Image.asset('assets/icons/logo-emblem-512.webp', height: 54, fit: BoxFit.contain),
            const SizedBox(width: 8),
            Text('كارت العضوية', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: t.heading)),
          ]),
          const SizedBox(height: 9),
          Container(height: 1, color: t.line),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
            child: cardData.isEmpty
                ? SizedBox(width: 200, height: 200, child: Center(child: Text(tokenLoading ? 'بنجهّز الكارت…' : 'الكارت مش جاهز\nمفيش توكن للعضو ده لسه', textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: muted, height: 1.7))))
                : QrImageView(data: cardData, size: 200, padding: EdgeInsets.zero, backgroundColor: Colors.white, eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF14274A)), dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF14274A))),
          ),
          const SizedBox(height: 8),
          Text(d.titledName(d.me), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: t.heading, height: 1.5)),
          Text(d.stageLabelOf(d.me), style: TextStyle(fontSize: M.meta, color: t.muted, height: 1.6)),
          if (d.isAdm && d.roleLabel(d.me, stage: false) != 'عضو') ...[
            const SizedBox(height: 6),
            Tag(d.me['r'] == 'stage' ? (d.me['g'] == 'f' ? 'شفتان' : 'القائد') : d.roleLabel(d.me)),
          ],
          if (code.isNotEmpty) ...[
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => copy(code),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(code, style: TextStyle(fontSize: 13, color: t.muted, letterSpacing: 1)),
                const SizedBox(width: 6),
                Icon(Icons.copy_rounded, size: 14, color: t.muted),
              ]),
            ),
          ],
          const SizedBox(height: 10),
          GestureDetector(
            onTap: changePhoto,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              decoration: BoxDecoration(color: t.dark ? const Color(0x298B7DFF) : const Color(0x1F2D2563), borderRadius: BorderRadius.circular(16)),
              child: busy
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: navyT))
                  : Text('تغيير الصورة الشخصية', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: navyT)),
            ),
          ),
          if (cardData.isNotEmpty)
            Theme(
              data: Theme.of(c).copyWith(textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: navyT))),
              child: Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
                TextButton.icon(onPressed: () => exportCard(context, {...d.me, 'code': code.isNotEmpty ? code : (d.me['i'] ?? ''), 'tok': token}, d, share: false), icon: const Icon(Icons.download_outlined), label: const Text('حفظ كصورة')),
                TextButton.icon(onPressed: () => exportCard(context, {...d.me, 'code': code.isNotEmpty ? code : (d.me['i'] ?? ''), 'tok': token}, d, share: true), icon: const Icon(Icons.share_outlined), label: const Text('مشاركة')),
              ]),
            ),
        ]),
      ),
      if (d.isAdm) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: const Alignment(-.57, -.82), end: const Alignment(.57, .82), colors: t.dark ? const [Color(0xFF2A2160), Color(0xFF15112F)] : const [Color(0xFF4A3D99), navy]),
            borderRadius: BorderRadius.circular(22),
            boxShadow: t.dark ? const [BoxShadow(color: Color(0x80000000), blurRadius: 36, offset: Offset(0, 16))] : const [BoxShadow(color: Color(0x382D2563), blurRadius: 30, offset: Offset(0, 14))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.star_rounded, size: 22, color: Colors.white)),
              const SizedBox(width: 11),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.roleLabel(d.me), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                Text(d.isSuper ? 'تدير كل المراحل والأدمنز' : 'عندك صلاحية النشر وإدارة الأعضاء', style: const TextStyle(fontSize: 11, color: Color(0xFFCFC9EE))),
              ])),
            ]),
            const SizedBox(height: 12),
            TapScale(
              scale: M.pressScale,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DashPage(d))),
              child: Container(height: 56, alignment: Alignment.center, decoration: BoxDecoration(color: t.dark ? const Color(0xEBFFFFFF) : Colors.white, borderRadius: BorderRadius.circular(18)), child: const Text('فتح الداشبورد', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: navy))),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 16),
      PriBtn(checking ? 'بنفحص...' : 'فحص التحديثات (النسخة $appVersion)', checkUpdate, sec: true),
      const SizedBox(height: 16),
      PriBtn('خروج', widget.onLogout, sec: true),
    ]);
  }
}


/// site .apl.mini: purple gradient card (gold glow circle), big white play button, title + kind, 30-bar wave, times.
class AudioMini extends StatelessWidget {
  final LibItem l;
  final String stageName;
  const AudioMini(this.l, this.stageName, {super.key});
  @override
  Widget build(BuildContext c) {
    final dark = Site.of(c).dark;
    return TapScale(
      scale: .98,
      onTap: () => Navigator.of(c).push(PageRouteBuilder(transitionDuration: M.sheet, pageBuilder: (_, __, ___) => AudioPage(l, stageName), transitionsBuilder: (_, a, __, ch) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: M.ease), child: ch))),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(begin: const Alignment(-0.42, -0.91), end: const Alignment(0.42, 0.91), stops: const [0, .72], colors: dark ? const [Color(0xFF2A2160), Color(0xFF120F2B)] : const [Color(0xFF4A3D99), Color(0xFF2D2563)]),
          boxShadow: dark ? const [BoxShadow(color: Color(0x8C000000), blurRadius: 36, offset: Offset(0, 16))] : const [BoxShadow(color: Color(0x472D2563), blurRadius: 32, offset: Offset(0, 16))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned(top: -60, left: -50, child: Container(width: 170, height: 170, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x38C9A24A)))),
          if (dark) Positioned(top: 0, left: 0, right: 0, child: Container(height: 1, color: const Color(0x1AFFFFFF))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              Container(
                width: 54, height: 54, alignment: Alignment.center,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [BoxShadow(color: Color(0x4D000000), blurRadius: 22, offset: Offset(0, 10))]),
                child: Icon(Icons.play_arrow_rounded, size: 32, color: Site.of(c).navy),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(prettyLibTitle(l), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white, height: 1.4)),
                  SizedBox(height: 31, child: Align(alignment: AlignmentDirectional.topStart, child: Padding(padding: const EdgeInsets.only(top: 8), child: Text('صوت${l.size.isEmpty ? '' : ' · ${l.size}'}', style: const TextStyle(fontSize: 10.5, color: Color(0xB3FFFFFF), height: 1.8))))),
                  const SizedBox(height: 7),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: SizedBox(
                      height: 32,
                      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                        for (var i = 0; i < 30; i++) ...[
                          if (i > 0) const SizedBox(width: 3),
                          Expanded(child: Center(child: Container(height: 8 + (math.sin(i * 1.7) * math.cos(i * .45)).abs() * 24 > 32 ? 32 : (8 + ((math.sin(i * 1.7) * math.cos(i * .45)).abs() * 24).round()).toDouble(), decoration: BoxDecoration(color: const Color(0x42FFFFFF), borderRadius: BorderRadius.circular(3))))),
                        ],
                      ]),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(l.dur.isEmpty ? '' : '0:00', style: const TextStyle(fontSize: 11.5, height: 1.9, fontWeight: FontWeight.w700, color: Color(0xD9FFFFFF), fontFeatures: [FontFeature.tabularFigures()])),
                      Text(l.dur, style: const TextStyle(fontSize: 11.5, height: 1.9, fontWeight: FontWeight.w700, color: Color(0xD9FFFFFF), fontFeatures: [FontFeature.tabularFigures()])),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

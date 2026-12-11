import 'package:cached_network_image/cached_network_image.dart';
import 'net_img.dart';
import 'site_sheet.dart';
import 'crop.dart';
import 'card_export.dart';
import 'age.dart';
import 'dart:async';
import 'dart:io' show File;
import 'dart:math';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'data.dart';
import 'photo.dart';
import 'rec_box.dart';
import 'tmp.dart';
import 'site_tokens.dart';
import 'qr.dart' show cardQrData;
import 'screens.dart' show LibTile, openLib;
import 'main.dart' show ThemeBtn, navy, ink, muted, bgDeco, fbOptions, loginKey, appToast, PageScroll;


String randDigits(int n) {
  final r = Random.secure();
  return List.generate(n, (_) => r.nextInt(10).toString()).join();
}

String randToken([int n = 24]) {
  const c = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = Random.secure();
  return List.generate(n, (_) => c[r.nextInt(c.length)]).join();
}

String siteLink(String tok) => 'https://abanoub-nassif.github.io/scouts-app/#q=$tok';

class DashPage extends StatefulWidget {
  final AppData data;
  /// golden previews only
  final List<Map<String, dynamic>>? previewMembers;
  /// golden previews only: the mic and the camera without a device
  final RecEngine? recEngine;
  final CamPick? camPick;
  final int initialTab;
  const DashPage(this.data, {super.key, this.previewMembers, this.recEngine, this.camPick, this.initialTab = 0});
  @override
  State<DashPage> createState() => _DashPageState();
}

class _DashPageState extends State<DashPage> {
  int tab = 0;
  List<Map<String, dynamic>> members = [];
  bool loadingMembers = false;
  String stageFilter = 'all', query = '';

  @override
  void initState() {
    super.initState();
    widget.data.addListener(_tick);
    tab = widget.initialTab;
    final dlg = Uri.base.queryParameters['dlg'];
    if (dlg != null) WidgetsBinding.instance.addPostFrameCallback((_) => Future.delayed(const Duration(milliseconds: 700), () {
      if (dlg == 'post') newPost(); else if (dlg == 'adm') newMember(admin: true); else if (dlg == 'mem') newMember(); else if (dlg == 'lib') newLib(); else if (dlg == 'qrok') qrSavedDialog(context, 'x://demo', 'Download/Scouts-QR-Cards/scouts-qr-cards.pdf'); else if (dlg == 'confirm') confirm('الخبر ده'); else if (dlg == 'member' && widget.previewMembers != null) showMember(widget.previewMembers![2]);
    }));
    if (Uri.base.queryParameters['drawer'] == '1') WidgetsBinding.instance.addPostFrameCallback((_) => Future.delayed(const Duration(milliseconds: 600), () => sk.currentState?.openDrawer()));
    if (widget.previewMembers != null) { members = widget.previewMembers!; } else { loadMembers(); }
  }

  void _tick() { if (mounted) setState(() {}); }

  @override
  void dispose() { widget.data.removeListener(_tick); super.dispose(); }

  Future<void> loadMembers() async {
    setState(() => loadingMembers = true);
    try {
      final col = FirebaseFirestore.instance.collection('members');
      final sn = await (isSup ? col.get() : col.where('s', isEqualTo: widget.data.stageKey).get());
      members = sn.docs.map((d) => {'uid': d.id, ...d.data()}).toList();
    } catch (_) {}
    if (mounted) setState(() => loadingMembers = false);
  }

  void toast(String m, [bool err = false]) => appToast(context, m, err);

  /// audience picker: one chip per option. Stored value is the same `s` field as always:
  /// 'all', a stage key (a / k / m ...) or 'admins'. Stage admins get their own stage + admins (firestore rules).
  Widget audPicker(String cur, void Function(String) on) {
    final d = widget.data;
    /* every admin sees the whole list, so he can see who else exists.
       the rules still let a stage admin publish only to his own stage or admins,
       so the chips he cannot use are shown dimmed and do not take a tap */
    final opts = <List<String>>[
      ['all', 'الكل'],
      for (final st in d.stages) if ('${st['k']}' != 'all') ['${st['k']}', d.stageLabel('${st['k']}')],
      ['admins', 'الأدمنز'],
    ];
    bool allowed(String k) => isSup || k == ownStage || k == 'admins';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('لمين', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: T.muted))),
      SizedBox(width: double.infinity, child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in opts)
          Builder(builder: (_) {
            final on2 = cur == o[0], ok = allowed(o[0]);
            final fg = on2 ? Colors.white : (ok ? (T.dark ? const Color(0xFFE6E2FF) : navy) : (T.dark ? const Color(0x66FFFFFF) : const Color(0x552D2563)));
            return GestureDetector(
              onTap: ok ? () => on(o[0]) : null,
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: on2 ? (T.dark ? const Color(0xFF6B5BE0) : navy) : (T.dark ? const Color(0x14FFFFFF) : const Color(0x0F2D2563)),
                ),
                /* Center(widthFactor 1) keeps the pill as wide as its label; a bare
                   alignment would make it fill the wrap and stack one per row */
                child: Center(widthFactor: 1, heightFactor: 1, child: Text(o[1], style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: fg))),
              ),
            );
          }),
      ])),
      if (!isSup)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text('اللي باهت مش متاح ليك، بتنشر لمرحلتك أو للأدمنز بس', style: TextStyle(fontSize: 11.5, color: T.muted))),
    ]);
  }


  /// news images: any number, picked from the gallery, shown as small removable thumbs
  Widget _imgPicker(List<XFile> imgs, void Function(VoidCallback) set, {bool locked = false}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (imgs.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: SizedBox(width: double.infinity, child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < imgs.length; i++)
          Stack(clipBehavior: Clip.none, children: [
            ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(File(imgs[i].path), width: 64, height: 64, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 64, height: 64, color: const Color(0x228B7DFF)))),
            PositionedDirectional(top: -6, end: -6, child: GestureDetector(
              onTap: () => set(() => imgs.removeAt(i)),
              child: Container(width: 22, height: 22, decoration: const BoxDecoration(color: Color(0xFF2D2563), shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 14, color: Colors.white)),
            )),
          ]),
      ]))),
      Row(children: [
        RoundBtn(
          icon: Icons.image_outlined,
          size: 68,
          tooltip: 'أضف صور',
          onTap: locked ? null : () async {
            final picked = await ImagePicker().pickMultiImage(maxWidth: 2000, maxHeight: 2000, imageQuality: 90);
            if (picked.isEmpty) return;
            set(() => imgs.addAll(picked));
          },
        ),
        const SizedBox(width: 14),
        Expanded(
          child: SideBtn(
            icon: Icons.add_photo_alternate_outlined,
            label: imgs.isEmpty ? 'أضف صور' : 'أضف صور (${imgs.length})',
            onTap: locked ? null : () async {
              final picked = await ImagePicker().pickMultiImage(maxWidth: 2000, maxHeight: 2000, imageQuality: 90);
              if (picked.isEmpty) return;
              set(() => imgs.addAll(picked));
            },
          ),
        ),
      ]),
    ]);
  }

  Future<void> newPost() async {
    final t = TextEditingController(), b = TextEditingController();
    String aud = isSup ? 'all' : ownStage;
    bool pin = false, saving = false;
    String err = '';
    final imgs = <XFile>[];
    /* the same shape as the library dialogs: the sheet stays open with «بيترفع...»
       until the images and the write land, and a failure keeps the title, the text
       and every picked image exactly as they were */
    Future<void> doSave(BuildContext c, StateSetter set) async {
      if (saving) return;
      set(() { err = ''; saving = true; });
      if (t.text.trim().isEmpty) { set(() { saving = false; err = 'اكتب عنوان'; }); return; }
      var a2 = aud;
      if (!isSup && a2 == 'all') a2 = ownStage;
      /* images go to Cloudinary like the site's post media: {k, url, pid, provider}.
         the list is copied first, so nothing changes under the loop */
      final pick = List<XFile>.of(imgs);
      final media = <Map<String, String>>[];
      try {
        for (final f in pick) {
          final r = await uploadImage(f);
          media.add({'k': 'image', 'url': r['url']!, 'pid': r['pid']!, 'provider': 'cloudinary'});
        }
      } catch (_) {
        if (!c.mounted) return;
        set(() { saving = false; err = 'مش قادر أرفع الصور، اتأكد من النت وجرب تاني'; });
        return;
      }
      /* closed mid-upload: nothing gets published after a cancel */
      if (!c.mounted) return;
      try {
        await FirebaseFirestore.instance.collection('posts').add({
          if (media.isNotEmpty) 'media': media,
          'kind': 'news', 's': a2, 'adm': a2 == 'admins' ? 1 : 0,
          't': t.text.trim(), 'body': b.text.trim(), 'by': widget.data.me['n'] ?? '',
          'pin': pin ? 1 : 0, 'ts': DateTime.now().millisecondsSinceEpoch,
          'uid': FirebaseAuth.instance.currentUser?.uid ?? '',
        });
      } catch (_) {
        set(() { saving = false; err = 'مش قادر أنشر، اتأكد من النت وجرب تاني'; });
        return;
      }
      if (c.mounted) Navigator.pop(c, true);
    }
    final ok = await showSiteDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => PopScope(
          canPop: !saving,
          child: SiteAlert(
          backgroundColor: const Color(0xFFFFFDF8),
          title: Text('خبر جديد', style: TextStyle(color: T.heading, fontWeight: FontWeight.w800, fontSize: 17)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: t, decoration: const InputDecoration(labelText: 'العنوان')),
              TextField(controller: b, maxLines: 3, decoration: const InputDecoration(labelText: 'النص')),
              const SizedBox(height: 12),
              _imgPicker(imgs, set, locked: saving),
              const SizedBox(height: 12),
              audPicker(aud, (v) => set(() => aud = v)),
              SwitchListTile(value: pin, onChanged: saving ? null : (v) => set(() => pin = v), title: const Text('تثبيت في الرئيسية')),
              if (err.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(err, style: const TextStyle(fontSize: 12.5, height: 1.35, color: Color(0xFFC62828), fontWeight: FontWeight.w700)),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(c, false), child: const Text('إلغاء')),
            TextButton(onPressed: saving ? null : () => doSave(c, set), child: Text(saving ? 'بيترفع...' : 'انشر')),
          ],
        )),
      ),
    );
    if (ok == true) toast('اتنشر');
  }

  /// the «ارفع ملف من الموبايل» control the three library dialogs share
  Widget libUpload({
    required void Function(VoidCallback) set,
    required bool upBusy,
    required void Function(bool) onBusy,
    required String Function() kindOf,
    required TextEditingController t,
    required TextEditingController u,
    required TextEditingController sz,
    required void Function(String pid) onPid,
    void Function(String name)? onName,
    void Function(String name)? onTitleFilled,
    void Function(Map<String, String> r)? onMeta,
    TextEditingController? durCtl,
    bool side = false,
  }) {
    final onTap = upBusy ? null : () async {
          final k0 = kindOf();
          final f = await pickLibFile(k0);
          if (f == null || f.path == null) return;
          onBusy(true);
          try {
            final r = await uploadPath(f.path!, f.name, k0, f.size);
            /* the kind moved while the file was going up: the result belongs to
               the old kind, so it is dropped instead of saved under the new one */
            if (kindOf() != k0) { onBusy(false); return; }
            u.text = r['url']!;
            onMeta?.call(r);
            onPid(r['pid']!);
            onName?.call(f.name);
            sz.text = '${(f.size / 1048576).toStringAsFixed(1)} MB';
            final k = kindOf();
            if (durCtl != null && (k == 'audio' || k == 'video')) {
              /* the length comes from the file itself, the same way a recording made here gets it */
              final ms = await mediaDurationMs(f.path!, k);
              if (ms > 0) { final s2 = ms ~/ 1000; durCtl.text = '${s2 ~/ 60}:${(s2 % 60).toString().padLeft(2, '0')}'; }
            }
            /* a phone file name is a UUID or a camera name: it must never become the item's
               title. Fill a readable label instead, the admin can still type over it */
            /* Bebo: the title is the name he types and only that, so the form is never
               filled from the file's own name */
            if (t.text.trim().isEmpty) {
              final base = f.name.replaceAll(RegExp(r'\.[^.]+$'), '');
              if (!looksLikeFileId(base)) { t.text = base; onTitleFilled?.call(base); }
            }
          } catch (e) {
            toast('الرفع فشل، جرب تاني', true);
          }
          onBusy(false);
        };
    if (side) return SideBtn(icon: Icons.upload_file, label: upBusy ? 'بيترفع...' : 'ارفع ملف من الموبايل', onTap: onTap);
    /* the same filled surface the round mic and camera use, so the three dialogs read as one family */
    final th = Site.of(context);
    final bg = th.dark ? const Color(0xFF6B5BE0) : const Color(0xFF2D2563);
    return Material(
      color: onTap == null ? bg.withAlpha(150) : bg,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (upBusy)
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            else
              const Icon(Icons.upload_file, size: 20, color: Colors.white),
            const SizedBox(width: 10),
            Text(upBusy ? 'بيترفع...' : 'ارفع ملف من الموبايل', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
          ]),
        ),
      ),
    );
  }

  Future<void> newLib({String presetKind = 'pdf', bool lockKind = false}) async {
    final t = TextEditingController(), u = TextEditingController(), sz = TextEditingController(), dur = TextEditingController();
    final th = Site.of(context);
    InputDecoration dec(String label) => InputDecoration(
            labelText: label,
            filled: true,
            fillColor: th.dark ? const Color(0x12FFFFFF) : const Color(0x0D2D2563),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: th.dark ? const Color(0xFF8B7DFF) : const Color(0xFF4A3D99), width: 1.4)),
          );
    String kind = presetKind, aud = isSup ? 'all' : ownStage, upPid = '';
    String capPath = '', capName = '', upName = '', autoName = '';
    /* what the upload said about a clip: url720, its shape, the poster, the length */
    Map<String, String> vmeta = {};
    /* the trash on a picked video or recording clears the pick and puts the form
       back to empty: no stale upload url, no auto-filled name, no leftover
       size or length, so a save after clearing can never post the old file */
    void clearPick(StateSetter set) {
      capPath = ''; capName = ''; upName = ''; upPid = ''; u.text = ''; vmeta = {};
      sz.text = ''; dur.text = '';
      if (autoName.isNotEmpty && t.text.trim() == autoName) t.text = '';
      autoName = '';
      set(() {});
    }
    /* read only, filled from the file itself: name, size, duration when it has one */
    String details() {
      final name = capName.isNotEmpty ? capName : upName;
      return [name, sz.text.trim(), dur.text.trim()].where((e) => e.isNotEmpty).join(' · ');
    }
    bool pin = false, upBusy = false, saving = false;
    String err = '';
    /* the save runs inside the dialog: it stays open with «بيترفع...» until the
       upload and the write finish, and keeps every field on a failure */
    Future<void> doSave(BuildContext c, StateSetter set) async {
      if (saving) return;
      set(() { err = ''; saving = true; });
      /* an unnamed file is still saved: it takes a readable name with the day, never the file's own
         name and never an id */
      final title = t.text.trim().isEmpty ? defaultTitle(kind) : t.text.trim();
      var uu = u.text.trim();
      if (capPath.isNotEmpty) {
        try {
          final f = File(capPath);
          final r = await uploadPath(capPath, capName.isEmpty ? 'ملف' : capName, kind, f.existsSync() ? f.lengthSync() : 0);
          uu = r['url']!; upPid = r['pid']!; vmeta = r;
        } catch (_) {
          set(() { saving = false; err = 'الرفع فشل، جرب تاني'; });
          return;
        }
      }
      /* the dialog can be dismissed while the file is still going up: nothing is
         written after that, so a cancel never saves silently */
      if (!c.mounted) return;
      if (uu.isEmpty) { set(() { saving = false; err = 'ارفع الملف الأول'; }); return; }
      try {
        final vw = int.tryParse(vmeta['w'] ?? '') ?? 0, vh = int.tryParse(vmeta['h'] ?? '') ?? 0;
        await FirebaseFirestore.instance.collection('library').add({
          'kind': kind, 's': aud, 'adm': aud == 'admins' ? 1 : 0, 't': title, 'url': uu,
          'sz': sz.text.trim(), 'dur': dur.text.trim().isNotEmpty ? dur.text.trim() : (vmeta['dur'] ?? ''),
          if (upPid.isNotEmpty) 'pid': upPid, 'by': widget.data.me['n'] ?? '',
          'pin': pin ? 1 : 0, 'ts': DateTime.now().millisecondsSinceEpoch,
          /* the same fields the site writes for a clip (cloud.js videoFields): without them the
             app built a w_720 copy of an odd shape (720x405 paints a green pad) and a fresh
             transformation showed 0:00 */
          if ((vmeta['url720'] ?? '').isNotEmpty) 'url720': vmeta['url720'],
          if (vw > 0 && vh > 0) 'w': vw,
          if (vw > 0 && vh > 0) 'h': vh,
          if ((vmeta['poster'] ?? '').isNotEmpty) 'poster': vmeta['poster'],
          if (vmeta['no720'] == '1') 'no720': 1,
        });
      } catch (_) {
        set(() { saving = false; err = 'مش قادر أحفظ'; });
        return;
      }
      /* the record is saved and points at the uploaded copy: the temporary file on the phone is
         dead weight from here on */
      dropTemp(capPath);
      if (c.mounted) Navigator.pop(c, true);
    }
    final ok = await showSiteDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => PopScope(
          canPop: !saving && !upBusy,
          child: SiteAlert(
          backgroundColor: const Color(0xFFFFFDF8),
          title: Text(presetKind == 'video' ? 'فيديو جديد' : presetKind == 'audio' ? 'صوتية جديدة' : 'ملف جديد', style: TextStyle(color: T.heading, fontWeight: FontWeight.w800, fontSize: 17)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: t,
                /* the label floats so the hint has the field to itself: an empty name shows
                   «اسم الفيديو» and the member sees the field is optional */
                decoration: dec('الاسم').copyWith(
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  hintText: kind == 'video' ? 'اسم الفيديو' : kind == 'audio' ? 'اسم التسجيل' : 'اسم الملف',
                ),
              ),
              if (kind == 'audio')
                RecBox(
                  engine: widget.recEngine,
                  next: libUpload(
                    set: set, upBusy: upBusy, onBusy: (v) => set(() => upBusy = v), kindOf: () => kind,
                    t: t, u: u, sz: sz, durCtl: dur, onPid: (pid) => upPid = pid, onName: (n) => upName = n, onTitleFilled: (n) => autoName = n, onMeta: (r) => vmeta = r, side: true,
                  ),
                  onRecorded: (path, name, bytes, secs) {
                    capPath = path; capName = name;
                    sz.text = '${(bytes / 1048576).toStringAsFixed(1)} MB';
                    dur.text = '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';
                    set(() {});
                  },
                  onCleared: () => clearPick(set),
                ),
              if (kind == 'video')
                CapBox(
                  picker: widget.camPick,
                  next: libUpload(
                    set: set, upBusy: upBusy, onBusy: (v) => set(() => upBusy = v), kindOf: () => kind,
                    t: t, u: u, sz: sz, durCtl: dur, onPid: (pid) => upPid = pid, onName: (n) => upName = n, onTitleFilled: (n) => autoName = n, onMeta: (r) => vmeta = r, side: true,
                  ),
                  onCaptured: (path, name, bytes, ms) {
                    capPath = path; capName = name;
                    sz.text = '${(bytes / 1048576).toStringAsFixed(1)} MB';
                    if (ms > 0) { final s2 = ms ~/ 1000; dur.text = '${s2 ~/ 60}:${(s2 % 60).toString().padLeft(2, '0')}'; }
                    set(() {});
                  },
                  onCleared: () => clearPick(set),
                ),
              if (kind == 'pdf')
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: libUpload(
                    set: set, upBusy: upBusy, onBusy: (v) => set(() => upBusy = v), kindOf: () => kind,
                    t: t, u: u, sz: sz, onPid: (pid) => upPid = pid, onName: (n) => upName = n, onTitleFilled: (n) => autoName = n, onMeta: (r) => vmeta = r,
                  ),
                ),
              if (details().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('\u2066${details()}\u2069', style: TextStyle(fontSize: 11.5, color: T.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              const SizedBox(height: 12),
              if (!lockKind) DropdownButtonFormField<String>(
                value: kind,
                decoration: dec('النوع'),
                items: const [
                  DropdownMenuItem(value: 'pdf', child: Text('PDF')),
                  DropdownMenuItem(value: 'video', child: Text('فيديو')),
                  DropdownMenuItem(value: 'audio', child: Text('صوت')),
                ],
                onChanged: upBusy ? null : (v) => set(() {
                  final k = v ?? 'pdf';
                  if (k == kind) return;
                  /* the picked file belongs to the old kind: an .m4a must never save as a PDF */
                  kind = k;
                  capPath = '';
                  capName = '';
                  upName = '';
                  upPid = '';
                  u.text = '';
                  sz.text = '';
                  dur.text = '';
                }),
              ),
              audPicker(aud, (v) => set(() => aud = v)),
              SwitchListTile(value: pin, onChanged: saving ? null : (v) => set(() => pin = v), title: const Text('تثبيت في الرئيسية')),
              if (err.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(err, style: const TextStyle(fontSize: 12.5, height: 1.35, color: Color(0xFFC62828), fontWeight: FontWeight.w700)),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(c, false), child: const Text('إلغاء')),
            TextButton(onPressed: saving ? null : () => doSave(c, set), child: Text(saving ? 'بيترفع...' : 'احفظ')),
          ],
        )),
      ),
    );
    if (ok == true) toast('اتحفظ');
  }

  Future<String> nextCode() async {
    /* a stage admin cannot list other stages, so the global max is out of reach:
       they get a 5-digit code that cannot clash with the SC-1001.. series */
    if (!isSup) {
      final used = members.map((m) => '${m['code'] ?? ''}').toSet();
      for (var i = 0; i < 20; i++) {
        final c = 'SC-${10000 + Random().nextInt(89999)}';
        if (!used.contains(c)) return c;
      }
    }
    try {
      final sn = await FirebaseFirestore.instance.collection('members').orderBy('codeNum', descending: true).limit(1).get();
      var last = sn.docs.isEmpty ? 1000 : ((sn.docs.first.data()['codeNum'] ?? 1000) as num).toInt();
      if (last < 1000) last = 1000;
      return 'SC-${last + 1}';
    } catch (_) {
      return 'SC-${1000 + Random().nextInt(8999)}';
    }
  }

  bool get isSup => ['super', 'owner'].contains(widget.data.me['r']);
  String get ownStage => widget.data.stageKey == 'all' ? 'k' : widget.data.stageKey;
  /* the rules: a stage admin may only touch their own stage, never admins-only posts */
  bool canTouch(String stage, {bool admins = false}) => isSup || (!admins && stage == widget.data.stageKey);

  Future<void> newMember({bool admin = false}) async {
    final n = TextEditingController(), dad = TextEditingController(), dadPh = TextEditingController();
    final mom = TextEditingController(), momPh = TextEditingController(), bd = TextEditingController(), addr = TextEditingController(), ownPh = TextEditingController();
    String st = widget.data.stageKey == 'all' ? 'k' : widget.data.stageKey;
    String g = 'm', role = 'stage';
    final ok = await showSiteDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SiteAlert(
          backgroundColor: const Color(0xFFFFFDF8),
          title: Text(admin?'أدمن جديد':'عضو جديد', style: TextStyle(color: T.heading, fontWeight: FontWeight.w800, fontSize: 17)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if(admin) DropdownButtonFormField<String>(value:role,decoration:const InputDecoration(labelText:'الصلاحية'),items:const[DropdownMenuItem(value:'stage',child:Text('أدمن مرحلة')),DropdownMenuItem(value:'super',child:Text('أدمن كبير'))],onChanged:(v)=>set(()=>role=v??'stage')),
              TextField(controller: n, decoration: const InputDecoration(labelText: 'الاسم')),
              if (admin) TextField(controller: ownPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفونه')),
              if (admin) TextField(controller: dadPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفون الأب (اختياري)')),
              if (!admin) ...[
                TextField(controller: ownPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفونه (اختياري)')),
                TextField(controller: dad, decoration: const InputDecoration(labelText: 'اسم الأب')),
                TextField(controller: dadPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفون الأب')),
                TextField(controller: mom, decoration: const InputDecoration(labelText: 'اسم الأم')),
                TextField(controller: momPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفون الأم')),
              ],
              TextField(controller: bd, decoration: const InputDecoration(labelText: 'تاريخ الميلاد')),
              TextField(controller: addr, decoration: const InputDecoration(labelText: 'العنوان')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: st,
                decoration: const InputDecoration(labelText: 'المرحلة'),
                items: [
                  for (final s in widget.data.stages.where((s) => isSup || s['k'] == widget.data.stageKey))
                    DropdownMenuItem(value: s['k'] as String, child: Text(widget.data.stageLabel(s['k'] as String))),
                ],
                onChanged: (v) => set(() => st = v ?? st),
              ),
              DropdownButtonFormField<String>(
                value: g,
                decoration: const InputDecoration(labelText: 'النوع'),
                items: const [
                  DropdownMenuItem(value: 'm', child: Text('ولد')),
                  DropdownMenuItem(value: 'f', child: Text('بنت')),
                ],
                onChanged: (v) => set(() => g = v ?? 'm'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('أضف')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (n.text.trim().isEmpty) { toast('اكتب اسم العضو', true); return; }
    if (admin && ownPh.text.trim().isEmpty) { toast('اكتب تليفون الأدمن', true); return; }
    if (!admin && dadPh.text.trim().isEmpty && momPh.text.trim().isEmpty) { toast('لازم رقم واحد على الأقل من أولياء الأمور', true); return; }
    if (!isSup && st != widget.data.stageKey) { toast('تقدر تضيف في مرحلتك بس', true); return; }
    try {
      final key = n.text.trim().replaceAll(RegExp(r'\s+'), ' ');
      final dup = await FirebaseFirestore.instance.collection('logins').doc(loginKey(key)).get();
      if (dup.exists) { toast('في عضو بنفس الاسم، زوّد اسم الأب', true); return; }
      final pass = randDigits(12);
      final email = 'm${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${Random().nextInt(1000)}@scouts.local';
      final second = await Firebase.initializeApp(name: 'creator${DateTime.now().millisecondsSinceEpoch}', options: fbOptions);
      String uid;
      try {
        final cred = await FirebaseAuth.instanceFor(app: second).createUserWithEmailAndPassword(email: email, password: pass);
        uid = cred.user!.uid;
        await FirebaseAuth.instanceFor(app: second).signOut();
      } finally {
        await second.delete();
      }
      final code = await nextCode();
      /* every account gets the same three documents, the admin included: the
         member document with its card token, the login name, and the card
         itself. An admin's card is how a lost one is replaced for someone else:
         any admin of the stage opens a colleague's card and uses it. The owner's
         card is the one exception: it is identity only and is not made here. */
      final tok = randToken();
      final db = FirebaseFirestore.instance;
      final lk = loginKey(key);
      final doc = <String, dynamic>{
        'n': key, 'key': key, 's': admin && role == 'super' ? 'all' : st, 'g': g, 'bd': bd.text.trim(), 'phone': ownPh.text.trim(),
        'dad': admin ? '' : dad.text.trim(), 'dadPh': dadPh.text.trim(),
        'mom': admin ? '' : mom.text.trim(), 'momPh': admin ? '' : momPh.text.trim(),
        'addr': admin ? '' : addr.text.trim(), 'notes': '', 'e': email, 'code': code,
        'codeNum': int.tryParse(code.replaceAll(RegExp(r'\D'), '')) ?? 0,
        'r': admin ? role : 'member', 'photo': '', 'ts': DateTime.now().millisecondsSinceEpoch,
        'join': admin ? '' : DateTime.now().toIso8601String().substring(0, 10),
        'createdBy': FirebaseAuth.instance.currentUser?.uid ?? '', 'tok': tok,
      };
      /* the member document goes first: the rules only let a stage admin write
         the logins and qr of a member that already exists */
      var wroteMember = false, wroteLogin = false, wroteCard = false;
      try {
        await db.collection('members').doc(uid).set(doc);
        wroteMember = true;
        await db.collection('logins').doc(lk).set({'e': email, 'uid': uid});
        wroteLogin = true;
        await db.collection('qr').doc(tok).set({'e': email, 'uid': uid, 'p': pass});
        wroteCard = true;
      } catch (e) {
        /* half-made account: undo whatever landed, and queue the auth account */
        final left = <String>[];
        if (wroteCard) { try { await db.collection('qr').doc(tok).delete(); } catch (_) { left.add(admin ? 'كارت الأدمن' : 'الكارت'); } }
        if (wroteLogin) { try { await db.collection('logins').doc(lk).delete(); } catch (_) { left.add('اسم الدخول'); } }
        if (wroteMember) { try { await db.collection('members').doc(uid).delete(); } catch (_) { left.add('ملف العضو'); } }
        var queued = true;
        try { await db.collection('deletions').add({'kind': 'auth', 'uid': uid, 'by': FirebaseAuth.instance.currentUser?.uid ?? '', 'ts': DateTime.now().millisecondsSinceEpoch, 'tries': 0, 'done': false}); } catch (_) { queued = false; }
        if (!queued) left.add('حسابه في Firebase');
        toast(left.isEmpty ? 'مقدرناش نضيف ${admin ? 'الأدمن' : 'العضو'}، ومفيش أي حاجة اتسجلت. جرب تاني' : 'فضل ${left.join(' و ')} ومنفعش يتمسح. كلم الأدمن الكبير يشيله', true);
        return;
      }
      await loadMembers();
      if (mounted) {
        await showSiteDialog(context: context, builder: (c) => SiteAlert(
          // theme-aware: T.ink/T.heading are light in the dark theme, so a hardcoded cream
          // sheet would leave the member name invisible (the same bug this release fixes)
          backgroundColor: T.dark ? const Color(0xFF14112B) : const Color(0xFFFFFDF8),
          title: Text(admin ? 'الأدمن اتضاف' : 'العضو اتضاف', style: TextStyle(color: T.heading, fontWeight: FontWeight.w800, fontSize: 17)),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('الاسم: $key', style: TextStyle(fontSize: 14, color: T.ink)),
            const SizedBox(height: 6),
            Text('كلمة السر: $pass', style: TextStyle(fontSize: 15, color: T.heading, fontWeight: FontWeight.w800, letterSpacing: 1)),
            const SizedBox(height: 6),
            Text('الكود: $code', style: TextStyle(fontSize: 14, color: T.muted)),
          ]),
          actions: [
            TextButton(onPressed: () { Clipboard.setData(ClipboardData(text: pass)); toast('اتنسخت'); }, child: const Text('انسخ كلمة السر')),
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('تمام')),
          ],
        ));
      }
    } catch (e) {
      toast('مش قادر أضيف العضو', true);
    }
  }

  Future<void> editMember(Map<String, dynamic> m) async {
    String v(String k) => '${m[k] ?? ''}';
    final n = TextEditingController(text: v('n')), dad = TextEditingController(text: v('dad')), dadPh = TextEditingController(text: v('dadPh'));
    final mom = TextEditingController(text: v('mom')), momPh = TextEditingController(text: v('momPh')), bd = TextEditingController(text: v('bd'));
    final addr = TextEditingController(text: v('addr')), notes = TextEditingController(text: v('notes')), ownPh = TextEditingController(text: v('phone'));
    final String r0 = roleOf(m);
    String st = v('s'), g = v('g') == 'f' ? 'f' : 'm', photo = v('photo'), role = r0 == 'super' ? 'super' : 'stage';
    final ok = await showSiteDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SiteAlert(
          backgroundColor: const Color(0xFFFFFDF8),
          title: Text('تعديل العضو', style: TextStyle(color: T.heading, fontWeight: FontWeight.w800, fontSize: 17)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextButton.icon(onPressed: () async {final picked=await pickPhoto();if(picked==null||!c.mounted)return;final f=await cropPhoto(c,picked);if(f==null)return;try{final up=await uploadImage(f);set(()=>photo=up['url']!);}catch(_){toast('مش قادر أرفع الصورة',true);}},icon:const Icon(Icons.photo_outlined),label:const Text('تغيير الصورة الشخصية')),
              TextField(controller: n, decoration: const InputDecoration(labelText: 'الاسم')),
              TextField(controller: ownPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفونه (اختياري)')),
              if (r0 == 'member') ...[
                TextField(controller: dad, decoration: const InputDecoration(labelText: 'اسم الأب')),
                TextField(controller: dadPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفون الأب')),
                TextField(controller: mom, decoration: const InputDecoration(labelText: 'اسم الأم')),
                TextField(controller: momPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفون الأم')),
              ],
              TextField(controller: bd, decoration: const InputDecoration(labelText: 'تاريخ الميلاد (سنة-شهر-يوم)')),
              TextField(controller: addr, decoration: const InputDecoration(labelText: 'العنوان')),
              if (r0 == 'member') TextField(controller: notes, decoration: const InputDecoration(labelText: 'ملاحظات')),
              if (isSup) DropdownButtonFormField<String>(
                value: widget.data.stages.any((x) => x['k'] == st) ? st : null,
                decoration: const InputDecoration(labelText: 'المرحلة'),
                items: [for (final x in widget.data.stages) DropdownMenuItem(value: x['k'] as String, child: Text(widget.data.stageLabel(x['k'] as String)))],
                onChanged: (x) => set(() => st = x ?? st),
              ),
              // an admin's role is edited here like the site's admin form; the owner's role is fixed
              if (isSup && r0 != 'member' && r0 != 'owner')
                DropdownButtonFormField<String>(
                  value: role,
                  decoration: const InputDecoration(labelText: 'الصلاحية'),
                  items: const [DropdownMenuItem(value: 'stage', child: Text('أدمن مرحلة')), DropdownMenuItem(value: 'super', child: Text('أدمن كبير'))],
                  onChanged: (x) => set(() => role = x ?? role),
                ),
              DropdownButtonFormField<String>(
                value: g,
                decoration: const InputDecoration(labelText: 'النوع'),
                items: const [DropdownMenuItem(value: 'm', child: Text('ولد')), DropdownMenuItem(value: 'f', child: Text('بنت'))],
                onChanged: (x) => set(() => g = x ?? 'm'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('احفظ')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final name = n.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) { toast('اكتب اسم العضو', true); return; }
    final uid = v('uid');
    if (uid.isEmpty) return;
    try {
      final db = FirebaseFirestore.instance;
      if (bd.text.trim().isNotEmpty) {
        final age = ageFromBirth(bd.text.trim()) ?? -1;
        if (age < 5 || age > 25) { toast('تاريخ الميلاد مش منطقي لعضو في الكشافة', true); return; }
      }
      final data = {'photo': photo, 'n': name, 'key': name, 's': st, 'g': g, 'bd': bd.text.trim(), 'phone': ownPh.text.trim(), 'addr': addr.text.trim()};
      /* guardian fields and notes are only on the form for a plain member; for an
         admin they are left out of the update so whatever is saved there is kept */
      if (r0 == 'member') data.addAll({'notes': notes.text.trim(), 'dad': dad.text.trim(), 'dadPh': dadPh.text.trim(), 'mom': mom.text.trim(), 'momPh': momPh.text.trim()});
      if(photo == v('photo')) data.remove('photo');
      if (isSup && r0 != 'member' && r0 != 'owner') { data['r'] = role; data['s'] = role == 'super' ? 'all' : (st == 'all' ? ownStage : st); }
      final old = v('n');
      if (name != old) {
        final dup = await db.collection('logins').doc(loginKey(name)).get();
        /* a login document that already points at this same account is this
           member's own, not somebody else's */
        if (dup.exists && '${(dup.data() ?? const {})['uid'] ?? ''}' != uid) { toast('في عضو بنفس الاسم، زوّد اسم الأب', true); return; }
      }
      await db.collection('members').doc(uid).update(data);
      if (name != old) {
        await db.collection('logins').doc(loginKey(name)).set({'e': v('e'), 'uid': uid});
        try { await db.collection('logins').doc(loginKey(old)).delete(); } catch (_) {}
      }
      m.addAll(data);
      toast('اتحفظ');
      if (mounted) setState(() {});
    } catch (_) {
      toast('مقدرتش أحفظ', true);
    }
  }

  /// Rotates one member's card: new password + token, old QR stops working (super/owner only, like the site)
  Future<bool> reissueOne(Map<String, dynamic> m) async {
    final db = FirebaseFirestore.instance;
    final tok = (m['tok'] ?? '') as String, uid = (m['uid'] ?? '') as String;
    if (tok.isEmpty || uid.isEmpty) return false;
    final q = await db.collection('qr').doc(tok).get();
    final d = q.data();
    if (d == null || '${d['p'] ?? ''}'.isEmpty) {
      // no card document, or one with no password in it: that card can never log
      // in. Drop the dead token and let the big admin issue a new card.
      try { await db.collection('members').doc(uid).update({'tok': null}); } catch (_) {}
      m['tok'] = '';
      return false;
    }
    final np = randDigits(12), nt = randToken();
    // password first, then the new card, then the member points at it: a page
    // closed in the middle must never leave a card holding a dead password
    final second = await Firebase.initializeApp(name: 'rot${DateTime.now().microsecondsSinceEpoch}', options: fbOptions);
    try {
      final a = FirebaseAuth.instanceFor(app: second);
      try {
        final cred = await a.signInWithEmailAndPassword(email: '${d['e']}', password: '${d['p']}');
        await cred.user!.updatePassword(np);
      } catch (e) {
        // the server may have applied the change although the answer was lost
        var applied = false;
        try {
          await FirebaseAuth.instanceFor(app: second).signInWithEmailAndPassword(email: '${d['e']}', password: np);
          applied = true;
        } catch (_) {}
        if (!applied) rethrow;
      }
      try {
        await db.collection('qr').doc(nt).set({'e': d['e'], 'uid': d['uid'], 'p': np});
      } catch (e) {
        // the password already changed: keep the card the member holds working
        try { await db.collection('qr').doc(tok).set({'e': d['e'], 'uid': d['uid'], 'p': np}); } catch (_) {}
        rethrow;
      }
      try {
        await db.collection('members').doc(uid).update({'tok': nt});
      } catch (e) {
        try { await db.collection('qr').doc(nt).delete(); } catch (_) {}
        rethrow;
      }
      try { await a.signOut(); } catch (_) {}
    } finally { try { await second.delete(); } catch (_) {} }
    try { await db.collection('qr').doc(tok).delete(); } catch (_) {}
    m['tok'] = nt;
    return true;
  }

  void queueDelete(String provider, String pid, String url) {
    if (pid.isEmpty) return;
    FirebaseFirestore.instance.collection('deletions').add({
      'provider': provider.isEmpty ? 'cloudinary' : provider, 'pid': pid, 'url': url,
      'by': FirebaseAuth.instance.currentUser?.uid ?? '', 'stage': widget.data.stageKey,
      'ts': DateTime.now().millisecondsSinceEpoch, 'tries': 0, 'done': false,
    }).catchError((_) => FirebaseFirestore.instance.collection('deletions').doc());
  }

  Future<bool> confirm(String what, [String verb = 'تمسح']) async {
    final ok = await showSiteDialog<bool>(context: context, builder: (c) => SiteAlert(
      backgroundColor: const Color(0xFFFFFDF8),
      title: Text('$verb $what؟', style: TextStyle(color: T.heading, fontWeight: FontWeight.w800, fontSize: 17)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ', style: TextStyle(fontSize: 15))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('امسح', style: TextStyle(fontSize: 15, color: Color(0xFFB3261E), fontWeight: FontWeight.w800))),
      ],
    ));
    return ok == true;
  }

  Future<void> removePost(Post p) async {
    if (!await confirm('الخبر ده')) return;
    try {
      await FirebaseFirestore.instance.collection('posts').doc(p.id).delete();
      for (final m in p.media) { queueDelete(m.provider, m.pid, m.src); }
      toast('اتمسح');
    } catch (_) { toast('مقدرش يمسح، جرب تاني', true); }
  }

  Future<void> removeLib(LibItem l) async {
    if (!await confirm('الملف ده')) return;
    try {
      await FirebaseFirestore.instance.collection('library').doc(l.id).delete();
      queueDelete(l.provider, l.pid, l.url);
      toast('اتمسح');
    } catch (_) { toast('مقدرش يمسح، جرب تاني', true); }
  }

  /// the owner and the super admins may delete anyone below them; a stage admin
  /// may delete a plain member of their own stage (the rules allow exactly that)
  bool canDeleteMember(Map<String, dynamic> m) {
    if (roleOf(m) == 'owner' || '${m['uid'] ?? ''}' == myUid) return false;
    if (isSup) return true;
    return widget.data.me['r'] == 'stage' && roleOf(m) == 'member' && '${m['s'] ?? ''}' == widget.data.stageKey;
  }

  Future<void> removeMember(Map<String, dynamic> m) async {
    if (!canDeleteMember(m)) { toast('مالكش صلاحية تمسح العضو ده', true); return; }
    if (!await confirm('${m['n'] ?? ''}')) return;
    final uid = '${m['uid'] ?? ''}';
    if (uid.isEmpty) { toast('العضو ده مش متسجل على السيرفر', true); return; }
    final db = FirebaseFirestore.instance;
    final me = FirebaseAuth.instance.currentUser?.uid ?? '';
    final now = DateTime.now().millisecondsSinceEpoch;
    try {
      /* everything is read before the first delete: a delete that fails half way
         has to be put back exactly as it was */
      final mdata = (await db.collection('members').doc(uid).get()).data();
      final tok = '${(mdata?['tok'] ?? m['tok']) ?? ''}';
      final name = '${mdata?['n'] ?? m['n'] ?? ''}';
      final lk = name.isEmpty ? '' : loginKey(name);
      Map<String, dynamic>? ldata, qdata;
      try {
        if (lk.isNotEmpty) ldata = (await db.collection('logins').doc(lk).get()).data();
        if (tok.isNotEmpty) qdata = (await db.collection('qr').doc(tok).get()).data();
      } catch (_) { toast('مقدرناش نقرا مستندات العضو، فمفيش أي حاجة اتمسحت', true); return; }
      /* a full copy goes to trash first: a delete nobody can undo is not a
         button a stage admin should have. The copy never holds the password. */
      try {
        await db.collection('trash').add({
          'kind': 'member', 'uid': uid, 'n': '${mdata?['n'] ?? m['n'] ?? ''}',
          'stage': '${mdata?['s'] ?? m['s'] ?? ''}', 'by': me, 'ts': now,
          'members': mdata ?? <String, dynamic>{}, 'logins': ldata ?? <String, dynamic>{},
          'qr': qdata == null ? <String, dynamic>{} : {'e': '${qdata['e'] ?? ''}', 'uid': '${qdata['uid'] ?? ''}'},
          'loginId': lk, 'qrId': tok,
        });
      } catch (_) { toast('مقدرناش نحفظ نسخة قبل المسح، فمفيش أي حاجة اتمسحت', true); return; }
      /* card, then login, then the member: the card and login rules check that
         the member still exists */
      final undo = <List<dynamic>>[];
      try {
        if (tok.isNotEmpty) { await db.collection('qr').doc(tok).delete(); undo.add(['qr', tok, qdata]); }
        if (lk.isNotEmpty) { await db.collection('logins').doc(lk).delete(); undo.add(['logins', lk, ldata]); }
        await db.collection('members').doc(uid).delete(); undo.add(['members', uid, mdata]);
      } catch (_) {
        var stuck = 0;
        for (final u in undo.reversed) {
          final data = u[2];
          if (data == null) continue;
          try { await db.collection('${u[0]}').doc('${u[1]}').set(data); } catch (_) { stuck++; }
        }
        toast(stuck > 0 ? 'مقدرش يمسح، وفضل $stuck مستند مش رجع. كلم الأدمن الكبير' : 'مقدرش يمسح، ورجعنا كل حاجة زي ما كانت', true);
        return;
      }
      /* the auth account cannot be deleted from here: it goes on the queue */
      final left = <String>[];
      try { await db.collection('deletions').add({'kind': 'auth', 'uid': uid, 'by': me, 'ts': now, 'tries': 0, 'done': false}); } catch (_) { left.add('حسابه في Firebase'); }
      try { await db.collection('deletions').add({'kind': 'qr-sweep', 'uid': uid, 'by': me, 'ts': now, 'tries': 0, 'done': false}); } catch (_) { left.add('كارت تاني'); }
      /* the photo is a file in the storage nothing removes with the member */
      var photoLeft = false;
      final photo = '${mdata?['photo'] ?? m['photo'] ?? ''}';
      final pm = RegExp(r'^https://res\.cloudinary\.com/[^/]+/(?:image|video)/upload/(?:v\d+/)?(.+)$').firstMatch(photo);
      if (pm != null) {
        try {
          await db.collection('deletions').add({'provider': 'cloudinary', 'pid': pm.group(1), 'url': photo, 'uid': uid, 'stage': '${mdata?['s'] ?? m['s'] ?? ''}', 'by': me, 'ts': now, 'tries': 0, 'done': false});
        } catch (_) { photoLeft = true; }
      }
      await loadMembers();
      final bits = <String>[];
      if (left.isNotEmpty) bits.add('${left.join(' و ')} لسه محتاج تنضيف');
      if (photoLeft) bits.add('صورته لسه في التخزين');
      toast(bits.isEmpty ? 'اتمسح' : 'اتمسح · ${bits.join(' · ')}', bits.isNotEmpty);
    } catch (_) { toast('مقدرش يمسح، جرب تاني', true); }
  }

  bool revoking = false;
  Future<void> revokeAll() async {
    if (widget.data.me['r'] != 'owner' || revoking) return;
    if (!await confirm('كل الكروت القديمة', 'تبطّل')) return;
    if (!await confirm('كل الكروت؟ العملية دي مينفعش ترجع فيها', 'متأكد إنك هتبطّل')) return;
    final me = FirebaseAuth.instance.currentUser?.uid;
    final rows = members.where((m) => '${m['tok'] ?? ''}'.isNotEmpty && '${m['uid'] ?? ''}'.isNotEmpty && m['uid'] != me).toList();
    setState(() => revoking = true);
    var ok = 0, bad = 0, streak = 0;
    var stopped = false;
    for (final m in rows) {
      try { if (await reissueOne(m)) { ok++; streak = 0; } else { bad++; streak++; } } catch (_) { bad++; streak++; }
      if (streak >= 5) { stopped = true; break; }
      if (mounted) toast('بنبدّل... ${ok + bad}/${rows.length}');
      await Future.delayed(Duration(milliseconds: (ok + bad) % 15 == 0 ? 4000 : 500));
    }
    if (mounted) setState(() => revoking = false);
    toast(stopped ? 'وقفت بعد $ok كارت. استنى دقيقتين وشغّلها تاني، الإعادة آمنة' : 'اتبدّل $ok كارت${bad > 0 ? ' · فشل $bad، شغّلها تاني للباقي (آمنة)' : ''}', stopped || bad > 0);
  }

  // ---------------------------------------------------------------- dashboard shell, same as the site's mobile dashboard
  final GlobalKey<ScaffoldState> sk = GlobalKey<ScaffoldState>();

  String get sf => isSup ? stageFilter : widget.data.stageKey;
  List<Post> get fPosts => widget.data.posts.where((p) => sf == 'all' || p.stage == sf || p.adm == 1 || p.stage == 'admins').toList();
  List<LibItem> get fLib => widget.data.library.where((l) => sf == 'all' ? (l.stage != 'admins' || widget.data.isAdm) : (l.stage == sf || (l.stage == 'admins' && widget.data.isAdm))).toList();
  /// a document with no role is a plain member, the same default the site uses
  static String roleOf(Map<String, dynamic> m) {
    final r = '${m['r'] ?? ''}'.trim();
    return r.isEmpty ? 'member' : r;
  }
  List<Map<String, dynamic>> get fMembers => members.where((m) => roleOf(m) == 'member' && (sf == 'all' || m['s'] == sf)).toList();

  SiteTheme get T => Site.of(context);

  Widget card(Widget child, {EdgeInsets pad = const EdgeInsets.fromLTRB(16, 15, 16, 15), double? w}) => Container(
        width: w ?? double.infinity,
        padding: pad,
        decoration: T.dark
            ? BoxDecoration(
                gradient: const LinearGradient(begin: Alignment(-0.42, -1), end: Alignment(0.42, 1), colors: [Color(0x13FFFFFF), Color(0x06FFFFFF)]),
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: const Color(0x14FFFFFF)),
                boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 34, offset: Offset(0, 14))])
            : BoxDecoration(color: const Color(0xD6FFFFFF), borderRadius: BorderRadius.circular(19), border: Border.all(color: const Color(0xEBFFFFFF)), boxShadow: const [BoxShadow(color: Color(0x17785A1E), blurRadius: 24, offset: Offset(0, 10))]),
        child: child,
      );

  Widget dbtn(String t, VoidCallback? onTap, {bool ghost = false, IconData? icon}) {
    final th = T;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: ghost ? null : th.priGrad,
          color: ghost ? (th.dark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF)) : null,
          border: ghost ? Border.all(color: th.dark ? const Color(0x1AFFFFFF) : const Color(0x1F2D2563), width: th.dark ? 1 : 1.5) : null,
          boxShadow: ghost ? null : th.priShadow,
        ),
        child: Center(widthFactor: 1, child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 18, color: ghost ? th.secText : Colors.white), const SizedBox(width: 6)],
          Text(t, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ghost ? th.secText : Colors.white)),
        ])),
      ),
    );
  }

  Widget av(String name, String photo, double size) => Container(
        width: size, height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: T.dark ? const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF8B7DFF), Color(0xFF5A49C9)]) : const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF4A3D99), navy]), image: photo.isNotEmpty ? DecorationImage(image: CachedNetworkImageProvider(photo), fit: BoxFit.cover) : null),
        alignment: Alignment.center,
        child: photo.isEmpty ? Text(name.trim().isEmpty ? '' : name.trim().characters.first, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * .4)) : null,
      );

  String get topTitle => isSup ? 'لوحة الأدمن الكبير' : 'لوحة القائد';
  String get topSub => widget.data.roleLabel(widget.data.me);

  Widget topBar(BuildContext c) {
    final me = widget.data.me;
    return Container(
      padding: EdgeInsets.fromLTRB(14, MediaQuery.paddingOf(c).top + 10, 14, 10),
      decoration: BoxDecoration(
        gradient: T.dark
            ? const LinearGradient(begin: Alignment(-.5, -1), end: Alignment(.5, 1), colors: [Color(0xEB18133C), Color(0xEB0A081A)])
            : const LinearGradient(begin: Alignment(-.5, -1), end: Alignment(.5, 1), colors: [Color(0xFF2F2769), Color(0xFF241D52)]),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
        boxShadow: const [BoxShadow(color: Color(0x382D2563), blurRadius: 26, offset: Offset(0, 12))],
      ),
      child: Row(children: [
        GestureDetector(
          onTap: () => sk.currentState?.openDrawer(),
          child: Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(13), border: Border.all(color: const Color(0x2EFFFFFF))), child: const Icon(Icons.menu_rounded, color: Colors.white, size: 22)),
        ),
        const SizedBox(width: 10),
        Container(width: 38, height: 38, padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(13)), child: Image.asset('assets/icons/logo-640.png', fit: BoxFit.contain, cacheWidth: 120)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(topTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white, height: 1.45)),
          Text(topSub, style: const TextStyle(fontSize: 13, color: Color(0xFFBDB6E4), height: 1.5)),
        ])),
        const SizedBox(width: 10),
        SizedBox(width: 38, height: 38, child: FittedBox(child: ThemeBtn())),
        const SizedBox(width: 10),
        av('${me['n'] ?? ''}', '${me['photo'] ?? ''}', 38),
      ]),
    );
  }

  Widget navItem(IconData ic, String t, int k) {
    final on = tab == k;
    return GestureDetector(
      onTap: () { Navigator.of(context).pop(); setState(() => tab = k); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 4), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(color: on ? const Color(0x26FFFFFF) : Colors.transparent, borderRadius: BorderRadius.circular(13)),
        child: Row(children: [
          Icon(ic, size: 19, color: on ? Colors.white : const Color(0xFFD6D0F2)),
          const SizedBox(width: 11),
          Text(t, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: on ? Colors.white : const Color(0xFFD6D0F2), height: 1.5)),
        ]),
      ),
    );
  }

  Widget drawer() => Drawer(
        width: 300,
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: T.dark ? const [Color(0xFF18133C), Color(0xFF0E0B24), Color(0xFF0A081A)] : const [Color(0xFF2B2360), Color(0xFF241D52), Color(0xFF1E1845)], stops: const [0, .6, 1])),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('كشافة مارمينا وأبي سيفين', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white, height: 1.5)),
                    const SizedBox(height: 4),
                    Text(topSub, style: const TextStyle(fontSize: 13, color: Color(0xFFBDB6E4), height: 1.5)),
                  ])),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x2EFFFFFF))), child: const Icon(Icons.close_rounded, color: Colors.white, size: 22)),
                  ),
                ]),
                const SizedBox(height: 14),
                Container(height: 1, color: const Color(0x1FFFFFFF)),
                const SizedBox(height: 10),
                navItem(Icons.dashboard_outlined, 'نظرة عامة', 0),
                navItem(Icons.groups_outlined, 'الأعضاء', 1),
                navItem(Icons.article_outlined, 'النشر', 2),
                navItem(Icons.local_library_outlined, 'المكتبة', 3),
                if (isSup) navItem(Icons.verified_user_outlined, 'الأدمنز', 4),
                const Spacer(),
                GestureDetector(
                  onTap: () { Navigator.of(context).pop(); Navigator.of(context).pop(); },
                  child: Container(
                    height: 48, alignment: Alignment.center,
                    decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x38FFFFFF), width: 1.5)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('رجوع للتطبيق', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                      SizedBox(width: 8),
                      Icon(Icons.chevron_left_rounded, color: Colors.white, size: 22),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );

  Widget stageChips() {
    if (!isSup) return const SizedBox.shrink();
    final d = widget.data;
    final th = T;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final k in ['all', ...d.stages.map((e) => '${e['k']}')])
          GestureDetector(
            onTap: () => setState(() => stageFilter = k),
            child: Container(
              height: 40, padding: const EdgeInsets.symmetric(horizontal: 15),
              decoration: BoxDecoration(
                gradient: stageFilter == k && th.dark ? th.priGrad : null,
                color: stageFilter == k ? (th.dark ? null : navy) : (th.dark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF)),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: stageFilter == k ? (th.dark ? const Color(0x00000000) : navy) : (th.dark ? const Color(0x1AFFFFFF) : const Color(0x1F2D2563))),
                boxShadow: stageFilter == k && th.dark ? const [BoxShadow(color: Color(0x596E5AFF), blurRadius: 18, offset: Offset(0, 6))] : null,
              ),
              child: Center(widthFactor: 1, child: Text(k == 'all' ? 'كل المراحل' : d.stageLabel(k), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: stageFilter == k ? Colors.white : th.secText))),
            ),
          ),
      ]),
    );
  }

  Widget fab() => GestureDetector(
        onTap: () {
          if (tab == 1) { newMember(); }
          else if (tab == 3) { newLib(); }
          else { newPost(); }
        },
        child: Container(
          width: 56, height: 56,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: T.priGrad, boxShadow: const [BoxShadow(color: Color(0x612D2563), blurRadius: 22, offset: Offset(0, 10))]),
          child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
        ),
      );

  @override
  Widget build(BuildContext c) {
    Widget body;
    switch (tab) {
      case 1: body = membersPanel(); break;
      case 2: body = postsPanel(); break;
      case 3: body = libraryPanel(); break;
      case 4: body = adminsPanel(); break;
      default: body = overviewPanel();
    }
    return Scaffold(
      key: sk,
      backgroundColor: Colors.transparent,
      drawer: drawer(),
      floatingActionButton: tab == 0 ? null : fab(),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      body: Container(
        child: Column(children: [
          topBar(c),
          Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 0), child: body)),
        ]),
      ),
    );
  }

  // ---------------------------------------------------------------- panels
  Widget empty(String t, {IconData icon = Icons.inbox_rounded}) => Padding(padding: const EdgeInsets.symmetric(vertical: 28), child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 34, weight: 200, color: T.muted.withOpacity(0.4)),
        const SizedBox(height: 8),
        Text(t, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: T.muted)),
      ])));

  Widget statCard(IconData ic, int n, String label) => Expanded(
        child: card(
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 38, height: 38, decoration: BoxDecoration(color: T.dark ? const Color(0x238B7DFF) : const Color(0x122D2563), borderRadius: BorderRadius.circular(12)), child: Icon(ic, size: 19, color: T.dark ? const Color(0xFFCFC9FF) : navy)),
              const SizedBox(width: 10),
              Text('$n', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: T.heading, height: 1)),
            ]),
            const SizedBox(height: 10),
            Text(label, style: TextStyle(fontSize: 14, color: T.muted)),
          ]),
          pad: const EdgeInsets.fromLTRB(15, 14, 15, 14),
        ),
      );

  Widget cardHead(String t, String em) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(t, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: T.heading)),
          Text(em, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: T.muted)),
        ]),
      );

  Widget lineRow(Widget lead, String title, String sub, {Widget? trailing, bool last = false}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: T.line))),
        child: Row(children: [
          lead,
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: T.heading)),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: T.muted)),
          ])),
          if (trailing != null) trailing,
        ]),
      );

  Widget iconBox(IconData ic) => Container(width: 34, height: 34, decoration: BoxDecoration(color: T.dark ? const Color(0x248B7DFF) : const Color(0x122D2563), borderRadius: BorderRadius.circular(11)), child: Icon(ic, size: 17, color: T.dark ? const Color(0xFFCFC9FF) : navy));

  IconData kindIcon(String k) => k == 'audio' ? Icons.music_note_outlined : (k == 'video' ? Icons.play_circle_outline : (k == 'news' ? Icons.article_outlined : Icons.insert_drive_file_outlined));

  Widget overviewPanel() {
    final d = widget.data;
    final ms = fMembers, ps = fPosts, ls = fLib;
    final nw = ([...ms]..sort((a, b) => joinedAt(b).compareTo(joinedAt(a)))).take(5).toList();
    return PageScroll(children: [
      stageChips(),
      Row(children: [statCard(Icons.groups_outlined, ms.length, sf == 'all' ? 'عضو' : 'عضو في المرحلة'), const SizedBox(width: 12), statCard(Icons.article_outlined, ps.length, 'منشور خبر')]),
      const SizedBox(height: 12),
      Row(children: [statCard(Icons.insert_drive_file_outlined, ls.where((l) => l.kind != 'audio').length, 'ملف وفيديو'), const SizedBox(width: 12), statCard(Icons.music_note_outlined, ls.where((l) => l.kind == 'audio').length, 'تسجيل صوتي')]),
      const SizedBox(height: 12),
      if (ps.isNotEmpty) ...[
      card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        cardHead('آخر المنشورات', '${ps.length} منشور'),
        if (ps.isEmpty) empty('لسه مفيش منشورات', icon: Icons.article_outlined),
        for (var i = 0; i < ps.take(4).length; i++)
          lineRow(iconBox(Icons.article_outlined), ps[i].title.isEmpty ? '(بدون عنوان)' : ps[i].title, ago(ps[i].ts), trailing: _tag(d.stageLabel(ps[i].stage)), last: i == ps.take(4).length - 1),
      ])),
      const SizedBox(height: 12),
      ],
      if (loadingMembers || nw.isNotEmpty) ...[
      card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        cardHead('أعضاء جداد', '${ms.length} أعضاء'),
        if (loadingMembers) const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator(color: navy, strokeWidth: 2.5))) else if (nw.isEmpty) empty('لسه مفيش أعضاء', icon: Icons.groups_outlined),
        for (var i = 0; i < nw.length; i++)
          GestureDetector(onTap:()=>showMember(nw[i]),child:lineRow(av('${nw[i]['n'] ?? ''}', '${nw[i]['photo'] ?? ''}', 36), '${nw[i]['n'] ?? ''}', '${dAge('${nw[i]['bd'] ?? ''}')} سنة · ${d.stageLabelOf(nw[i])}${'${nw[i]['phone'] ?? ''}'.isEmpty ? '' : ' · ${nw[i]['phone']}'}', last: i == nw.length - 1)),
      ])),
      const SizedBox(height: 12),
      ],
      card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('نشر سريع', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: T.heading))),
        Row(children: [
          quickTile(Icons.article_outlined, 'خبر جديد', newPost, primary: true),
          const SizedBox(width: 10),
          quickTile(Icons.description_outlined, 'ملف جديد', () => newLib()),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          quickTile(null, 'فيديو جديد', () => newLib(presetKind: 'video', lockKind: true)),
          const SizedBox(width: 10),
          quickTile(Icons.mic_none_rounded, 'صوتية جديدة', () => newLib(presetKind: 'audio', lockKind: true)),
        ]),
      ])),
      const SizedBox(height: 84),
    ]);
  }

  Widget quickTile(IconData? ic, String t, VoidCallback onTap, {bool primary = false}) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: primary ? T.priGrad : null,
              color: primary ? null : (T.dark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF)),
              border: primary ? null : Border.all(color: T.dark ? const Color(0x1AFFFFFF) : const Color(0x1F2D2563)),
              boxShadow: primary ? T.priShadow : null,
            ),
            child: Row(children: [
              /* the site's quick-publish buttons carry no icon; a tile with none is text only */
              if (ic != null) ...[Icon(ic, size: 22, color: primary ? Colors.white : T.secText), const SizedBox(width: 8)],
              Expanded(child: Text(t, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: primary ? Colors.white : T.heading))),
            ]),
          ),
        ),
      );

  Widget _tag(String t) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: T.dark ? const Color(0x298B7DFF) : const Color(0x142D2563), borderRadius: BorderRadius.circular(99)), child: Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: T.dark ? const Color(0xFFC9C2FF) : navy)));

  Widget panelHead(String t, String sub, Widget action) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(child: card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: T.heading)),
          const SizedBox(height: 4),
          Text(sub, style: TextStyle(fontSize: 14.5, color: T.muted, height: 1.5)),
        ]), pad: const EdgeInsets.fromLTRB(18, 16, 18, 16))),
        const SizedBox(width: 10),
        action,
      ]);

  Future<void> togglePin(String col, String id, int cur) async {
    try { await FirebaseFirestore.instance.collection(col).doc(id).update({'pin': cur == 1 ? 0 : 1}); } catch (_) { toast('مقدرش أثبّت، جرب تاني', true); }
  }

  Widget roundBtn(IconData ic, VoidCallback f, {bool on = false, bool danger = false, double size = 34}) {
    final th = T;
    return GestureDetector(
      onTap: f,
      child: Container(
        width: size, height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          color: on ? const Color(0xFFC9A24A) : danger ? (th.dark ? const Color(0x24FF6B5B) : const Color(0x14B3261E)) : (th.dark ? const Color(0x248B7DFF) : const Color(0x122D2563)),
        ),
        child: Icon(ic, size: 17, color: on ? Colors.white : danger ? (th.dark ? const Color(0xFFFF8A7A) : const Color(0xFFB3261E)) : (th.dark ? const Color(0xFFCFC9FF) : navy)),
      ),
    );
  }

  Widget postsPanel() {
    final d = widget.data;
    final ps = fPosts;
    return PageScroll(children: [
      stageChips(),
      panelHead(sf == 'all' ? 'كل المنشورات' : 'منشورات ${d.stageLabel(sf)}', 'اختار المرحلة اللي تنشر لها', dbtn('نشر جديد', newPost)),
      const SizedBox(height: 12),
      card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (ps.isEmpty) empty('لسه مفيش منشورات', icon: Icons.article_outlined),
        for (var i = 0; i < ps.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(border: i == ps.length - 1 ? null : Border(bottom: BorderSide(color: T.line))),
            child: Row(children: [
              iconBox(Icons.article_outlined),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ps[i].title.isEmpty ? '(بدون عنوان)' : ps[i].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: T.heading, height: 1.5)),
                Text(ago(ps[i].ts), style: TextStyle(fontSize: 13, color: T.muted, height: 1.5)),
              ])),
              _tag(d.stageLabel(ps[i].stage)),
              if (canTouch(ps[i].stage)) ...[
                const SizedBox(width: 8),
                roundBtn(Icons.push_pin_outlined, () => togglePin('posts', ps[i].id, ps[i].pin), on: ps[i].pin == 1),
                const SizedBox(width: 6),
                roundBtn(Icons.delete_outline_rounded, () => removePost(ps[i]), danger: true),
              ],
            ]),
          ),
      ])),
      const SizedBox(height: 84),
    ]);
  }

  Widget libraryPanel() {
    final d = widget.data;
    final ls = fLib;
    final vis = ls.where((l) => l.kind != 'audio').toList();
    Widget tile(LibItem l) => Stack(children: [
          LibTile(l),
          if (canTouch(l.stage))
            Positioned(
              top: 8, left: 8,
              child: Row(children: [
                roundBtn(Icons.push_pin_outlined, () => togglePin('library', l.id, l.pin), on: l.pin == 1, size: 32),
                const SizedBox(width: 6),
                roundBtn(Icons.delete_outline_rounded, () => removeLib(l), danger: true, size: 32),
              ]),
            ),
        ]);
    return PageScroll(children: [
      stageChips(),
      panelHead('ملفات وصوتيات المرحلة', 'اللي بيظهر لأعضاء ${sf == 'all' ? 'المراحل' : d.stageLabel(sf)} في المكتبة', dbtn('رفع ملف', newLib)),
      const SizedBox(height: 12),
      if (ls.isEmpty) card(empty('لسه مفيش ملفات', icon: Icons.auto_stories_outlined)),
      for (final l in vis) Padding(padding: const EdgeInsets.only(bottom: 14), child: tile(l)),
      for (final l in ls.where((l) => l.kind == 'audio')) Padding(padding: const EdgeInsets.only(bottom: 12), child: tile(l)),
      const SizedBox(height: 84),
    ]);
  }

  Widget libCard(LibItem l, AppData d) {
    final audio = l.kind == 'audio', vid = l.kind == 'video';
    return GestureDetector(
      /* the dashboard opens media in the app's own players: the browser showed a black box for
         a clip and took audio off to the site */
      onTap: () {
        if (l.url.isEmpty) { toast('الملف ده مش متاح', true); return; }
        openLib(context, l, stageName: d.stageLabel(l.stage));
      },
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: const Color(0xD6FFFFFF), borderRadius: BorderRadius.circular(19), border: Border.all(color: const Color(0xEBFFFFFF)), boxShadow: const [BoxShadow(color: Color(0x17785A1E), blurRadius: 24, offset: Offset(0, 10))]),
        child: Row(children: [
          SizedBox(width: 104, height: 96, child: l.poster.isNotEmpty ? NetImg(l.poster, fit: BoxFit.cover, error: libArt(l)) : libArt(l)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (prettyLibTitle(l).isNotEmpty) Text(prettyLibTitle(l), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: T.heading, height: 1.4)),
            const SizedBox(height: 4),
            Text('${l.kind == 'pdf' ? 'PDF' : audio ? 'صوتية' : vid ? 'فيديو' : l.kind}${l.size.isEmpty ? '' : ' · ${l.size}'} · ${d.stageLabel(l.stage)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: muted)),
            if (audio) const Padding(padding: EdgeInsets.only(top: 6), child: Row(children: [Icon(Icons.play_circle_fill_rounded, size: 22, color: navy), SizedBox(width: 6), Text('شغّل الصوت', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: navy))])),
          ])),
          if (canTouch(l.stage))
            Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: GestureDetector(onTap: () => removeLib(l), child: Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0x14B3261E), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.delete_outline, color: Color(0xFFB3261E), size: 19)))),
        ]),
      ),
    );
  }

  Widget libArt(LibItem l) {
    if (l.kind == 'audio') {
      return Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF4A3D99), Color(0xFF2D2563)])),
        child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [for (final h in [12.0, 26.0, 18.0, 34.0, 22.0, 30.0, 14.0]) Container(width: 3, height: h, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: const Color(0xFFF8ECD0), borderRadius: BorderRadius.circular(2)))])),
      );
    }
    if (l.kind == 'video') {
      return Container(color: const Color(0xFF1D1745), child: const Center(child: Icon(Icons.play_circle_outline, size: 40, color: Color(0xFFF8ECD0))));
    }
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 34, height: 5, color: const Color(0xFF2D2563)),
        const SizedBox(height: 8),
        for (final w in [0.9, 0.7, 0.82, 0.6]) Padding(padding: const EdgeInsets.only(bottom: 5), child: FractionallySizedBox(widthFactor: w, child: Container(height: 4, color: const Color(0x332D2563)))),
        const Spacer(),
        const Align(alignment: Alignment.bottomLeft, child: Text('PDF', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF7D5D14), letterSpacing: 1))),
      ]),
    );
  }

  Widget membersPanel() {
    final q = query.trim().toLowerCase();
    final shown = fMembers.where((m) => q.isEmpty || '${m['n'] ?? ''} ${m['code'] ?? ''} ${m['phone'] ?? ''} ${m['dadPh'] ?? ''} ${m['momPh'] ?? ''}'.toLowerCase().contains(q)).toList();
    final d = widget.data;
    return PageScroll(children: [
      stageChips(),
      Row(children: [
        Expanded(child: Container(
          height: 46, padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(color: T.dark ? const Color(0x12FFFFFF) : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: T.dark ? const Color(0x1AFFFFFF) : const Color(0x2E2D2563), width: 1.5)),
          child: Row(children: [
            Icon(Icons.search_rounded, size: 19, color: T.muted),
            const SizedBox(width: 8),
            Expanded(child: TextField(onChanged: (v) => setState(() => query = v), style: TextStyle(fontSize: 15, color: T.dark ? const Color(0xFFE9E7F5) : ink), decoration: const InputDecoration(border: InputBorder.none, isDense: true, hintText: 'دوّر بالاسم أو الكود أو الرقم', hintStyle: TextStyle(color: muted, fontSize: 14.5)))),
          ]),
        )),
        const SizedBox(width: 9),
        dbtn('عضو جديد', newMember),
      ]),
      const SizedBox(height: 9),
      Wrap(spacing: 9, runSpacing: 9, children: [
        dbtn('تحميل QR الكل PDF', () => exportQrPdf(context, fMembers, widget.data), ghost: true),
        if (d.me['r'] == 'owner') dbtn(revoking ? 'بنبدّل...' : 'إبطال كل الكروت', revoking ? null : revokeAll, ghost: true),
      ]),
      const SizedBox(height: 12),
      if (loadingMembers) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: navy))),
      if (!loadingMembers && shown.isEmpty) card(empty('مفيش عضو بالاسم ده', icon: Icons.search_off_rounded)),
      if (shown.isNotEmpty)
        card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < shown.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => showMember(shown[i]),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(border: i == shown.length - 1 ? null : Border(bottom: BorderSide(color: T.line))),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      av('${shown[i]['n'] ?? ''}', '${shown[i]['photo'] ?? ''}', 36),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${shown[i]['n'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: T.heading, height: 1.5)),
                        Text('${shown[i]['code'] ?? ''} · ${d.stageLabelOf(shown[i])} · ${dAge('${shown[i]['bd'] ?? ''}')} سنة', style: TextStyle(fontSize: 13, color: T.muted, height: 1.5)),
                      ])),
                    ]),
                    const SizedBox(height: 6),
                    Text('الموبايل  ${'${shown[i]['phone'] ?? ''}'.isEmpty ? '—' : shown[i]['phone']}', style: TextStyle(fontSize: 13, color: T.muted, height: 1.5)),
                    Text('الأب  ${'${shown[i]['dadPh'] ?? ''}'.isEmpty ? '—' : shown[i]['dadPh']}', style: TextStyle(fontSize: 13, color: T.muted, height: 1.5)),
                  ])),
                  Icon(Icons.chevron_left_rounded, color: T.muted, size: 22),
                ]),
              ),
            ),
        ])),
      const SizedBox(height: 84),
    ]);
  }

  static const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

  /// what an unnamed library item is called: «فيديو 11 ديسمبر»
  static String defaultTitle(String kind, [DateTime? at]) {
    final d = at ?? DateTime.now();
    final k = kind == 'video' ? 'فيديو' : kind == 'audio' ? 'تسجيل صوتي' : 'ملف';
    return '$k ${d.day} ${_months[d.month - 1]}';
  }
  String dDate(String bd) {
    final x = DateTime.tryParse(bd);
    return x == null ? '—' : '${x.day} ${_months[x.month - 1]} ${x.year}';
  }

  String get myUid { try { return FirebaseAuth.instance.currentUser?.uid ?? ''; } catch (_) { return ''; } }

  /// newest first by the join date the site shows, falling back to the record time
  int joinedAt(Map<String, dynamic> m) {
    final j = DateTime.tryParse('${m['join'] ?? ''}');
    if (j != null) return j.millisecondsSinceEpoch;
    final t = m['ts'];
    return t is num ? t.toInt() : 0;
  }

  Widget adminCard(Map<String, dynamic> m) {
    final d = widget.data;
    final qrData = cardQrData(m);
    final owner = m['r'] == 'owner';
    Widget field(String l, String v) => Padding(padding: const EdgeInsets.only(bottom: 5), child: Row(children: [
          SizedBox(width: 62, child: Text(l, style: TextStyle(fontSize: 14, color: T.muted))),
          Expanded(child: Text(v, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: T.heading))),
        ]));
    Widget small(String t, VoidCallback onTap) => Expanded(child: GestureDetector(onTap: onTap, child: Container(height: 46, alignment: Alignment.center, decoration: BoxDecoration(color: T.dark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF), borderRadius: BorderRadius.circular(15), border: Border.all(color: T.dark ? const Color(0x1AFFFFFF) : const Color(0x1F2D2563), width: T.dark ? 1 : 1.5)), child: Text(t, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: T.heading)))));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(padding: const EdgeInsets.all(3), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x332D2563), blurRadius: 12, offset: Offset(0, 4))]), child: av('${m['n'] ?? ''}', '${m['photo'] ?? ''}', 64)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.titledName(m), softWrap: true, style: TextStyle(fontSize: 17, height: 1.4, fontWeight: FontWeight.w800, color: T.heading)),
            const SizedBox(height: 8),
            Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), decoration: BoxDecoration(color: owner ? (T.dark ? const Color(0xFF6B5BE0) : navy) : (T.dark ? const Color(0x2EB9AEFF) : const Color(0x142D2563)), borderRadius: BorderRadius.circular(99)), child: Text(d.roleLabel(m), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: owner ? Colors.white : (T.dark ? const Color(0xFFE4DFFF) : navy)))),
          ])),
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(children: [
            field('ميلاده', dDate('${m['bd'] ?? ''}')),
            field('السن', '${dAge('${m['bd'] ?? ''}')} سنة'),
            field('الموبايل', '${m['phone'] ?? ''}'.isEmpty ? '—' : '${m['phone']}'),
          ])),
          const SizedBox(width: 10),
          Container(
            width: 78, height: 78, padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x1F2D2563))),
            child: qrData.isEmpty ? const SizedBox() : QrImageView(data: qrData, padding: EdgeInsets.zero, backgroundColor: Colors.white, eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF14274A)), dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF14274A))),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          small('الكارت', () => showMember(m)),
          const SizedBox(width: 8),small('QR PDF', () => exportQrPdf(context,[m],widget.data)),
          const SizedBox(width: 8),
          if (isSup || roleOf(m) == 'member') small('تعديل', () => editMember(m)),
          if (isSup && !owner && m['uid'] != myUid) ...[
            const SizedBox(width: 8),
            GestureDetector(onTap: () => removeMember(m), child: Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0x14B3261E), borderRadius: BorderRadius.circular(15)), child: const Icon(Icons.delete_outline, color: Color(0xFFB3261E), size: 20))),
          ],
        ]),
      ])),
    );
  }

  Widget sectionTitle(String t, int n) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
        child: Row(children: [
          Text(t, style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, color: T.heading)),
          const SizedBox(width: 8),
          Container(width: 34, height: 28, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0x1AC9A24A), borderRadius: BorderRadius.circular(99)), child: Text('$n', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: T.heading))),
        ]),
      );

  Widget adminsPanel() {
    final big = members.where((m) => m['r'] == 'super' || m['r'] == 'owner').toList();
    final st = members.where((m) => m['r'] == 'stage' && (sf == 'all' || m['s'] == sf)).toList();
    return PageScroll(children: [
      stageChips(),
      card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('الأدمنز', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: T.heading)),
      ]), pad: const EdgeInsets.fromLTRB(18, 16, 18, 16)),
      const SizedBox(height: 14),
      Wrap(spacing:8,runSpacing:8,children:[if (isSup) dbtn('أدمن جديد',()=>newMember(admin:true)),dbtn('تحميل QR الأدمنز PDF',()=>exportQrPdf(context,[...big,...st],widget.data),ghost:true)]),
      if (loadingMembers) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: navy))),
      sectionTitle('الأدمنز الكبار', big.length),
      for (final m in big) adminCard(m),
      sectionTitle('أدمنز المراحل', st.length),
      if (st.isEmpty) card(empty('لسه مفيش أدمنز مراحل', icon: Icons.admin_panel_settings_outlined)),
      for (final m in st) adminCard(m),
      const SizedBox(height: 84),
    ]);
  }

  // ---------------------------------------------------------------- member sheet
  Widget _mSec(String title, IconData ic, List<Widget> rows) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
        decoration: BoxDecoration(color: T.secBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: T.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(ic, size: 18, color: T.navy2),
            const SizedBox(width: 8),
            Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: T.navy2)),
          ]),
          const SizedBox(height: 6),
          ...rows,
        ]),
      );

  Widget _mRow(String label, String val, {bool phone = false, bool last = false}) {
    final empty = val == '—';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: T.line))),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: T.muted)),
          const SizedBox(height: 3),
          Text(val, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: empty ? T.muted : T.ink, height: 1.4)),
        ])),
        if (phone && !empty) ...[
          _mAct(Icons.call_rounded, () => launchUrl(Uri.parse('tel:$val'))),
          const SizedBox(width: 8),
          _mAct(Icons.copy_rounded, () { Clipboard.setData(ClipboardData(text: val)); toast('اتنسخ'); }),
        ],
      ]),
    );
  }

  Widget _mAct(IconData ic, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(width: 38, height: 38, decoration: BoxDecoration(color: T.dark ? const Color(0x238B7DFF) : const Color(0x122D2563), borderRadius: BorderRadius.circular(12)), child: Icon(ic, size: 18, color: T.navy2)),
      );

  Widget _mChip(String t, {bool strong = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: strong ? (T.dark ? const Color(0x338B7DFF) : const Color(0x1F2D2563)) : T.secBg, borderRadius: BorderRadius.circular(99), border: Border.all(color: T.line)),
        child: Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: strong ? T.secText : T.muted, letterSpacing: .4)),
      );

  Future<void> showMember(Map<String, dynamic> m) async {
    final d = widget.data;
    final tok = '${m['tok'] ?? ''}';
    final qrData = cardQrData(m);
    final isAdminCard = roleOf(m) != 'member';
    /* the owner's card is identity only; an admin's card logs in like a member's */
    final identityOnly = qrData.startsWith('SCOUTS1.');
    String v(String k) => '${m[k] ?? ''}'.isEmpty ? '—' : '${m[k]}';
    final age = '${m['bd'] ?? ''}'.isEmpty ? '—' : '${dAge('${m['bd'] ?? ''}')} سنة';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: T.dark ? const Color(0xFF14112B) : const Color(0xFFFFFDF8),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (c) => DraggableScrollableSheet(
        expand: false, initialChildSize: .9, minChildSize: .5, maxChildSize: .96,
        builder: (c, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 10, 16, 28), children: [
          Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: T.line, borderRadius: BorderRadius.circular(9)))),
          const SizedBox(height: 14),
          // profile header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: T.dark ? const [Color(0x338B7DFF), Color(0x0FFFFFFF)] : const [Color(0x1F4A3D99), Color(0x0A2D2563)]),
              borderRadius: BorderRadius.circular(22), border: Border.all(color: T.line)),
            child: Row(children: [
              av('${m['n'] ?? ''}', '${m['photo'] ?? ''}', 66),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.titledName(m), style: TextStyle(fontSize: 19.5, fontWeight: FontWeight.w800, color: T.heading, height: 1.3)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  if ('${m['code'] ?? ''}'.isNotEmpty) _mChip('${m['code']}', strong: true),
                  _mChip(d.stageLabelOf(m)),
                  _mChip(d.roleLabel(m, stage: false)),
                ]),
              ])),
              GestureDetector(onTap: () => Navigator.pop(c), child: Container(width: 38, height: 38, decoration: BoxDecoration(color: T.secBg, borderRadius: BorderRadius.circular(13), border: Border.all(color: T.line)), child: Icon(Icons.close_rounded, color: T.ink, size: 20))),
            ]),
          ),
          const SizedBox(height: 14),
          // QR card
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(color: T.secBg, borderRadius: BorderRadius.circular(22), border: Border.all(color: T.line)),
            child: Column(children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 6))]),
                child: qrData.isEmpty
                    ? SizedBox(width: 170, height: 170, child: Center(child: Text('الكارت مش جاهز\nمفيش توكن للعضو ده لسه', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: const Color(0xFF5B6274), height: 1.7))))
                    : QrImageView(data: qrData, size: 170, padding: EdgeInsets.zero, backgroundColor: Colors.white, eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF14274A)), dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF14274A))),
              ),
              const SizedBox(height: 10),
              Text(isAdminCard ? (identityOnly ? 'كارت الأدمن · هوية بس، مش بيدخل' : 'كارت الأدمن') : 'كارت العضو', style: TextStyle(fontSize: 13, color: T.muted)),
            ]),
          ),
          const SizedBox(height: 14),
          _mSec('البيانات الأساسية', Icons.person_rounded, [
            _mRow('الاسم الكامل', v('n')),
            _mRow('النوع', m['g'] == 'f' ? 'بنت' : 'ولد'),
            _mRow('تاريخ الميلاد', dDate('${m['bd'] ?? ''}')),
            _mRow('السن', age),
            _mRow('المرحلة', d.stageLabelOf(m), last: true),
          ]),
          _mSec('التواصل', Icons.phone_rounded, [
            _mRow('الموبايل', v('phone'), phone: true),
            _mRow('العنوان', v('addr'), last: true),
          ]),
          /* an admin's sheet has no guardian block and no notes block; a plain member's keeps both */
          if (!isAdminCard) ...[
            _mSec('ولي الأمر', Icons.family_restroom_rounded, [
              _mRow('اسم الأب', v('dad')),
              _mRow('رقم الأب', v('dadPh'), phone: true),
              _mRow('اسم الأم', v('mom')),
              _mRow('رقم الأم', v('momPh'), phone: true, last: true),
            ]),
            _mSec('ملاحظات', Icons.sticky_note_2_rounded, [_mRow('ملاحظات', v('notes'), last: true)]),
          ],
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (isSup || m['r'] == 'member') dbtn('تعديل', () { Navigator.pop(c); editMember(m); }),
            if (isSup && tok.isNotEmpty) dbtn('إعادة إصدار الكارت', () async {
              Navigator.pop(c);
              final ok = await confirm('كارت ${m['n']} (القديم هيبطل)', 'تعيد إصدار');
              if (!ok) return;
              try {
                final made = await reissueOne(m);
                toast(made ? 'اتعمل كارت جديد نزّل الكارت تاني' : 'الكارت ده ميت — امسح العضو وضيفه من جديد عشان ياخد كارت', !made);
              } catch (_) { toast('مقدرتش أعيد الإصدار', true); }
              if (mounted) { setState(() {}); showMember(m); }
            }, ghost: true),
            if (qrData.isNotEmpty) dbtn('QR PDF',()=>exportQrPdf(context,[m],d),ghost:true),
            if (qrData.isNotEmpty) dbtn('حفظ كصورة', () => exportCard(context, m, d, share: false), ghost: true),
            if (qrData.isNotEmpty) dbtn('مشاركة', () => exportCard(context, m, d, share: true), ghost: true),
            if (tok.isNotEmpty) dbtn('انسخ اللينك', () { Clipboard.setData(ClipboardData(text: cardQrData(m))); toast('اتنسخ'); }, ghost: true),
            if (canDeleteMember(m)) dbtn('مسح', () { Navigator.pop(c); removeMember(m); }, ghost: true),
          ]),
        ]),
      ),
    );
  }
}

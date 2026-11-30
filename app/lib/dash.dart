import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter/material.dart';
import 'data.dart';
import 'screens.dart';
import 'photo.dart';
import 'main.dart' show navy, ink, muted, bgDeco, fbOptions, loginKey, appToast;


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
  const DashPage(this.data, {super.key});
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
    loadMembers();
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

  Future<void> newPost() async {
    final t = TextEditingController(), b = TextEditingController();
    String aud = isSup ? 'all' : ownStage;
    bool pin = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: const Color(0xFFFFFDF8),
          title: const Text('خبر جديد', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 17)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: t, decoration: const InputDecoration(labelText: 'العنوان')),
              TextField(controller: b, maxLines: 3, decoration: const InputDecoration(labelText: 'النص')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: aud,
                decoration: const InputDecoration(labelText: 'لمين'),
                items: [
                  if (isSup) const DropdownMenuItem(value: 'all', child: Text('الكل')),
                  DropdownMenuItem(value: ownStage, child: Text('مرحلة ${widget.data.stageLabel(ownStage)}')),
                  const DropdownMenuItem(value: 'admins', child: Text('الأدمنز فقط')),
                ],
                onChanged: (v) => set(() => aud = v ?? 'all'),
              ),
              SwitchListTile(value: pin, onChanged: (v) => set(() => pin = v), title: const Text('تثبيت في الرئيسية')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('انشر')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (t.text.trim().isEmpty) { toast('اكتب عنوان', true); return; }
    if (!isSup && aud == 'all') aud = ownStage;
    try {
      await FirebaseFirestore.instance.collection('posts').add({
        'kind': 'news', 's': aud, 'adm': aud == 'admins' ? 1 : 0,
        't': t.text.trim(), 'body': b.text.trim(), 'by': widget.data.me['n'] ?? '',
        'pin': pin ? 1 : 0, 'ts': DateTime.now().millisecondsSinceEpoch,
        'uid': FirebaseAuth.instance.currentUser?.uid ?? '',
      });
      toast('اتنشر ✓');
    } catch (_) {
      toast('مش قادر أنشر', true);
    }
  }

  Future<void> newLib() async {
    final t = TextEditingController(), u = TextEditingController(), sz = TextEditingController(), dur = TextEditingController();
    String kind = 'pdf', aud = isSup ? 'all' : ownStage, upPid = '';
    bool pin = false, upBusy = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: const Color(0xFFFFFDF8),
          title: const Text('ملف جديد', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 17)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: t, decoration: const InputDecoration(labelText: 'الاسم')),
              TextField(controller: u, decoration: const InputDecoration(labelText: 'لينك الملف (res.cloudinary.com فقط)')),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: OutlinedButton.icon(
                  onPressed: upBusy ? null : () async {
                    final f = await pickLibFile(kind);
                    if (f == null || f.path == null) return;
                    set(() => upBusy = true);
                    try {
                      final r = await uploadPath(f.path!, f.name, kind, f.size);
                      u.text = r['url']!; upPid = r['pid']!;
                      sz.text = '${(f.size / 1048576).toStringAsFixed(1)} MB';
                      if (t.text.trim().isEmpty) t.text = f.name.replaceAll(RegExp(r'\.[^.]+$'), '');
                    } catch (e) { toast('الرفع فشل، جرب تاني', true); }
                    set(() => upBusy = false);
                  },
                  icon: const Icon(Icons.upload_file),
                  label: Text(upBusy ? 'بيترفع...' : 'ارفع ملف من الموبايل'),
                ),
              ),
              TextField(controller: sz, decoration: const InputDecoration(labelText: 'الحجم')),
              TextField(controller: dur, decoration: const InputDecoration(labelText: 'المدة (صوت/فيديو)')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: kind,
                decoration: const InputDecoration(labelText: 'النوع'),
                items: const [
                  DropdownMenuItem(value: 'pdf', child: Text('PDF')),
                  DropdownMenuItem(value: 'video', child: Text('فيديو')),
                  DropdownMenuItem(value: 'audio', child: Text('صوت')),
                ],
                onChanged: (v) => set(() => kind = v ?? 'pdf'),
              ),
              DropdownButtonFormField<String>(
                value: aud,
                decoration: const InputDecoration(labelText: 'لمين'),
                items: [
                  if (isSup) const DropdownMenuItem(value: 'all', child: Text('الكل')),
                  DropdownMenuItem(value: ownStage, child: Text('مرحلة ${widget.data.stageLabel(ownStage)}')),
                ],
                onChanged: (v) => set(() => aud = v ?? ownStage),
              ),
              SwitchListTile(value: pin, onChanged: (v) => set(() => pin = v), title: const Text('تثبيت في الرئيسية')),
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
    if (t.text.trim().isEmpty) { toast('اكتب اسم الملف', true); return; }
    final uu = u.text.trim();
    if (uu.isNotEmpty && !uu.startsWith('https://res.cloudinary.com/btzuhvgh/')) { toast('اللينك لازم يكون من Cloudinary بتاعنا', true); return; }
    try {
      await FirebaseFirestore.instance.collection('library').add({
        'kind': kind, 's': aud, 't': t.text.trim(), 'url': u.text.trim(),
        'sz': sz.text.trim(), 'dur': dur.text.trim(), if (upPid.isNotEmpty) 'pid': upPid, 'by': widget.data.me['n'] ?? '',
        'pin': pin ? 1 : 0, 'ts': DateTime.now().millisecondsSinceEpoch,
      });
      toast('اتحفظ ✓');
    } catch (_) {
      toast('مش قادر أحفظ', true);
    }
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

  Future<void> newMember() async {
    final n = TextEditingController(), dad = TextEditingController(), dadPh = TextEditingController();
    final mom = TextEditingController(), momPh = TextEditingController(), bd = TextEditingController(), addr = TextEditingController();
    String st = widget.data.stageKey == 'all' ? 'k' : widget.data.stageKey;
    String g = 'm';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: const Color(0xFFFFFDF8),
          title: const Text('عضو جديد', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 17)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: n, decoration: const InputDecoration(labelText: 'الاسم')),
              TextField(controller: dad, decoration: const InputDecoration(labelText: 'اسم الأب')),
              TextField(controller: dadPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفون الأب')),
              TextField(controller: mom, decoration: const InputDecoration(labelText: 'اسم الأم')),
              TextField(controller: momPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفون الأم')),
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
    if (dadPh.text.trim().isEmpty && momPh.text.trim().isEmpty) { toast('لازم رقم واحد على الأقل من أولياء الأمور', true); return; }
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
      final tok = randToken();
      final db = FirebaseFirestore.instance;
      final lk = loginKey(key);
      try {
        await db.collection('members').doc(uid).set({
          'n': key, 'key': key, 's': st, 'g': g, 'bd': bd.text.trim(), 'phone': '',
          'dad': dad.text.trim(), 'dadPh': dadPh.text.trim(), 'mom': mom.text.trim(), 'momPh': momPh.text.trim(),
          'addr': addr.text.trim(), 'notes': '', 'e': email, 'code': code,
          'codeNum': int.tryParse(code.replaceAll(RegExp(r'\D'), '')) ?? 0,
          'r': 'member', 'photo': '', 'ts': DateTime.now().millisecondsSinceEpoch,
          'createdBy': FirebaseAuth.instance.currentUser?.uid ?? '', 'tok': tok,
        });
        await db.collection('logins').doc(lk).set({'e': email, 'uid': uid});
        await db.collection('qr').doc(tok).set({'e': email, 'uid': uid, 'p': pass});
      } catch (e) {
        /* half-made member: undo what landed so nothing is left dangling */
        try { await db.collection('qr').doc(tok).delete(); } catch (_) {}
        try { await db.collection('logins').doc(lk).delete(); } catch (_) {}
        try { await db.collection('members').doc(uid).delete(); } catch (_) {}
        try { await db.collection('deletions').add({'kind': 'auth', 'uid': uid, 'by': FirebaseAuth.instance.currentUser?.uid ?? '', 'ts': DateTime.now().millisecondsSinceEpoch, 'tries': 0, 'done': false}); } catch (_) {}
        rethrow;
      }
      await loadMembers();
      if (mounted) {
        await showDialog(context: context, builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFFFFFDF8),
          title: const Text('العضو اتضاف ✓', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 17)),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('الاسم: $key', style: const TextStyle(fontSize: 14, color: ink)),
            const SizedBox(height: 6),
            Text('كلمة السر: $pass', style: const TextStyle(fontSize: 15, color: navy, fontWeight: FontWeight.w800, letterSpacing: 1)),
            const SizedBox(height: 6),
            Text('الكود: $code', style: const TextStyle(fontSize: 14, color: muted)),
          ]),
          actions: [
            TextButton(onPressed: () { Clipboard.setData(ClipboardData(text: pass)); toast('اتنسخت ✓'); }, child: const Text('انسخ كلمة السر')),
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
    final addr = TextEditingController(text: v('addr')), notes = TextEditingController(text: v('notes'));
    String st = v('s'), g = v('g') == 'f' ? 'f' : 'm';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: const Color(0xFFFFFDF8),
          title: const Text('تعديل العضو', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 17)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: n, decoration: const InputDecoration(labelText: 'الاسم')),
              TextField(controller: dad, decoration: const InputDecoration(labelText: 'اسم الأب')),
              TextField(controller: dadPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفون الأب')),
              TextField(controller: mom, decoration: const InputDecoration(labelText: 'اسم الأم')),
              TextField(controller: momPh, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'تليفون الأم')),
              TextField(controller: bd, decoration: const InputDecoration(labelText: 'تاريخ الميلاد (سنة-شهر-يوم)')),
              TextField(controller: addr, decoration: const InputDecoration(labelText: 'العنوان')),
              TextField(controller: notes, decoration: const InputDecoration(labelText: 'ملاحظات')),
              if (isSup) DropdownButtonFormField<String>(
                value: widget.data.stages.any((x) => x['k'] == st) ? st : null,
                decoration: const InputDecoration(labelText: 'المرحلة'),
                items: [for (final x in widget.data.stages) DropdownMenuItem(value: x['k'] as String, child: Text(widget.data.stageLabel(x['k'] as String)))],
                onChanged: (x) => set(() => st = x ?? st),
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
        final t = DateTime.tryParse(bd.text.trim());
        final age = t == null ? -1 : DateTime.now().difference(t).inDays / 365.25;
        if (age < 5 || age > 25) { toast('تاريخ الميلاد مش منطقي لعضو في الكشافة', true); return; }
      }
      final data = {'n': name, 'key': name, 's': st, 'g': g, 'bd': bd.text.trim(), 'dad': dad.text.trim(), 'dadPh': dadPh.text.trim(), 'mom': mom.text.trim(), 'momPh': momPh.text.trim(), 'addr': addr.text.trim(), 'notes': notes.text.trim()};
      final old = v('n');
      if (name != old) {
        final dup = await db.collection('logins').doc(loginKey(name)).get();
        if (dup.exists) { toast('في عضو بنفس الاسم، زوّد اسم الأب', true); return; }
      }
      await db.collection('members').doc(uid).update(data);
      if (name != old) {
        await db.collection('logins').doc(loginKey(name)).set({'e': v('e'), 'uid': uid});
        try { await db.collection('logins').doc(loginKey(old)).delete(); } catch (_) {}
      }
      m.addAll(data);
      toast('اتحفظ ✓');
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
    if (d == null) return false;
    final np = randDigits(12), nt = randToken();
    // new card first, password last, roll back if the password change fails
    await db.collection('qr').doc(nt).set({'e': d['e'], 'uid': d['uid'], 'p': np});
    try {
      await db.collection('members').doc(uid).update({'tok': nt});
    } catch (e) {
      try { await db.collection('qr').doc(nt).delete(); } catch (_) {}
      rethrow;
    }
    final second = await Firebase.initializeApp(name: 'rot${DateTime.now().microsecondsSinceEpoch}', options: fbOptions);
    try {
      final a = FirebaseAuth.instanceFor(app: second);
      final cred = await a.signInWithEmailAndPassword(email: '${d['e']}', password: '${d['p']}');
      await cred.user!.updatePassword(np);
      await a.signOut();
    } catch (e) {
      // the server may have applied the change although the answer was lost: if the new password works, keep the new card
      var applied = false;
      try {
        await FirebaseAuth.instanceFor(app: second).signInWithEmailAndPassword(email: '${d['e']}', password: np);
        applied = true;
      } catch (_) {}
      if (!applied) {
        try { await db.collection('members').doc(uid).update({'tok': tok}); } catch (_) {}
        try { await db.collection('qr').doc(nt).delete(); } catch (_) {}
        rethrow;
      }
    } finally { try { await second.delete(); } catch (_) {} }
    try { await db.collection('qr').doc(tok).delete(); } catch (_) {}
    m['tok'] = nt;
    return true;
  }

  Future<void> showCard(Map<String, dynamic> m) async {
    final tok = (m['tok'] ?? '') as String;
    final link = tok.isEmpty ? '' : siteLink(tok);
    await showDialog(context: context, builder: (c) => AlertDialog(
      backgroundColor: const Color(0xFFFFFDF8),
      title: Text((m['n'] ?? '') as String, style: const TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 16)),
      content: SizedBox(
        width: 240,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (link.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Text('الكارت مش جاهز\nمفيش توكن للعضو ده لسه', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: muted)))
          else ...[
            Container(color: Colors.white, padding: const EdgeInsets.all(8), child: QrImageView(data: link, size: 200, backgroundColor: Colors.white)),
            const SizedBox(height: 10),
            Text((m['code'] ?? '') as String, style: const TextStyle(fontSize: 14, color: muted, letterSpacing: 1)),
          ],
        ]),
      ),
      actions: [
        if (isSup || m['r'] == 'member') TextButton(onPressed: () { Navigator.pop(c); editMember(m); }, child: const Text('تعديل')),
        if (isSup && tok.isNotEmpty) TextButton(onPressed: () async {
          Navigator.pop(c);
          final ok = await confirm('كارت ${m['n']} (القديم هيبطل)', 'تعيد إصدار');
          if (!ok) return;
          try { toast(await reissueOne(m) ? 'اتعمل كارت جديد ✓' : 'مفيش كارت للعضو ده', false); } catch (_) { toast('مقدرتش أعيد الإصدار', true); }
          if (mounted) { setState(() {}); showCard(m); }
        }, child: const Text('إعادة إصدار')),
        if (link.isNotEmpty) TextButton(onPressed: () { Clipboard.setData(ClipboardData(text: link)); toast('اتنسخ ✓'); }, child: const Text('انسخ اللينك')),
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('تمام')),
      ],
    ));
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
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      backgroundColor: const Color(0xFFFFFDF8),
      title: Text('$verb $what؟', style: const TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 17)),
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
      toast('اتمسح ✓');
    } catch (_) { toast('مقدرش يمسح، جرب تاني', true); }
  }

  Future<void> removeLib(LibItem l) async {
    if (!await confirm('الملف ده')) return;
    try {
      await FirebaseFirestore.instance.collection('library').doc(l.id).delete();
      queueDelete(l.provider, l.pid, l.url);
      toast('اتمسح ✓');
    } catch (_) { toast('مقدرش يمسح، جرب تاني', true); }
  }

  Future<void> removeMember(Map<String, dynamic> m) async {
    if (!isSup) { toast('المالك بس اللي يقدر يمسح عضو', true); return; }
    if (!await confirm('العضو ده')) return;
    final uid = (m['uid'] ?? '') as String;
    if (uid.isEmpty) return;
    final db = FirebaseFirestore.instance;
    try {
      var tok = (m['tok'] ?? '') as String;
      await db.collection('members').doc(uid).delete();
      final n = ((m['n'] ?? '') as String).replaceAll(RegExp(r'\s+'), ' ');
      if (n.isNotEmpty) { try { await db.collection('logins').doc(loginKey(n)).delete(); } catch (_) {} }
      if (tok.isNotEmpty) { try { await db.collection('qr').doc(tok).delete(); } catch (_) {} }
      try { await db.collection('deletions').add({'kind': 'auth', 'uid': uid, 'by': FirebaseAuth.instance.currentUser?.uid ?? '', 'ts': DateTime.now().millisecondsSinceEpoch, 'tries': 0, 'done': false}); } catch (_) {}
      await loadMembers();
      toast('اتمسح ✓');
    } catch (_) { toast('مقدرش يمسح، جرب تاني', true); }
  }

  @override
  Widget build(BuildContext c) {
    final d = widget.data;
    return Scaffold(
      body: Container(
        decoration: bgDeco(),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                GestureDetector(onTap: () => Navigator.pop(c), child: Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xD9FFFFFF), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.arrow_forward, color: navy, size: 20))),
                const SizedBox(width: 12),
                const Text('لوحة التحكم', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: navy)),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                for (final e in [['الأخبار', 0], ['المكتبة', 1], ['الأعضاء', 2], if (isSup) ['الأدمنز', 3]])
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => tab = e[1] as int),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(color: tab == e[1] ? navy : const Color(0xCCFFFFFF), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0x1A2D2563))),
                        child: Text(e[0] as String, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: tab == e[1] ? Colors.white : navy)),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 14),
              Expanded(child: tab == 3 ? adminsList() : (tab == 2 ? membersList() : feedList(d, tab == 0))),
            ]),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: navy,
        onPressed: tab == 0 ? newPost : (tab == 1 ? newLib : newMember),
        // the admins tab is read-only here: adding admins stays on the site
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(tab == 0 ? 'خبر جديد' : (tab == 1 ? 'ملف جديد' : 'عضو جديد'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget feedList(AppData d, bool news) {
    if (news) {
      final items = d.posts;
      if (items.isEmpty) return const Empty('مفيش أخبار');
      return ListView(children: [
        for (final p in items)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: cardDeco(),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.title.isEmpty ? '(بدون عنوان)' : p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: navy)),
                const SizedBox(height: 4),
                Text('${p.adm == 1 ? 'الأدمنز' : d.stageLabel(p.stage)} · ${ago(p.ts)}${p.pin == 1 ? ' · مثبّت' : ''}', style: const TextStyle(fontSize: 13, color: muted)),
              ])),
              if (canTouch(p.stage, admins: p.adm == 1)) IconButton(onPressed: () => removePost(p), icon: const Icon(Icons.delete_outline, color: Color(0xFFB3261E), size: 20)),
            ]),
          ),
      ]);
    }
    final items = d.library;
    if (items.isEmpty) return const Empty('مفيش ملفات');
    return ListView(children: [
      for (final l in items)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: cardDeco(),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: navy)),
              const SizedBox(height: 4),
              Text('${l.kind.toUpperCase()} · ${d.stageLabel(l.stage)}${l.pin == 1 ? ' · مثبّت' : ''}', style: const TextStyle(fontSize: 13, color: muted)),
            ])),
            if (canTouch(l.stage)) IconButton(onPressed: () => removeLib(l), icon: const Icon(Icons.delete_outline, color: Color(0xFFB3261E), size: 20)),
          ]),
        ),
    ]);
  }

  Widget adminsList() {
    final adm = members.where((m) => (m['r'] ?? 'member') != 'member').toList();
    if (adm.isEmpty) return const Empty('مفيش أدمنز');
    String role(String r) => r == 'owner' ? 'المالك' : (r == 'super' ? 'أدمن كبير' : 'قائد مرحلة');
    return ListView(children: [
      for (final m in adm)
        GestureDetector(
          onTap: () => showCard(m),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: cardDeco(),
            child: Row(children: [
              CircleAvatar(radius: 16, backgroundColor: navy, child: Text(((m['n'] ?? '') as String).isEmpty ? '' : ((m['n'] ?? '') as String).characters.first, style: const TextStyle(color: Colors.white, fontSize: 13))),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((m['n'] ?? '') as String, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ink)),
                Text('${role('${m['r']}')} · ${widget.data.stageLabel('${m['s'] ?? ''}')}', style: const TextStyle(fontSize: 13, color: muted)),
              ])),
            ]),
          ),
        ),
    ]);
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

  Widget membersList() {
    if (loadingMembers) return const Center(child: CircularProgressIndicator(color: navy));
    final d = widget.data;
    final shown = members.where((m) {
      if ((m['r'] ?? 'member') != 'member') return false;
      if (stageFilter != 'all' && m['s'] != stageFilter) return false;
      final q = query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return '${m['n'] ?? ''} ${m['code'] ?? ''}'.toLowerCase().contains(q);
    }).toList();
    Widget stat(String label, int n) => Expanded(child: Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: cardDeco(),
      child: Column(children: [
        Text('$n', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: navy)),
        Text(label, style: const TextStyle(fontSize: 13, color: muted)),
      ]),
    ));
    return ListView(children: [
      Row(children: [stat('عضو', members.where((m) => (m['r'] ?? 'member') == 'member').length), stat('خبر', d.posts.length), stat('ملف', d.library.length)]),
      const SizedBox(height: 10),
      if (widget.data.me['r'] == 'owner') Align(alignment: Alignment.centerRight, child: TextButton(onPressed: revoking ? null : revokeAll, child: Text(revoking ? 'بنبدّل...' : 'إبطال كل الكروت', style: const TextStyle(color: Color(0xFFC0392B), fontSize: 14)))),
      TextField(
        onChanged: (v) => setState(() => query = v),
        decoration: const InputDecoration(hintText: 'دوّر بالاسم أو الكود', prefixIcon: Icon(Icons.search), filled: true, fillColor: Color(0xD9FFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide.none)),
      ),
      if (isSup) ...[
        const SizedBox(height: 8),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          for (final k in ['all', ...d.stages.map((e) => '${e['k']}')])
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: ChoiceChip(
                label: Text(k == 'all' ? 'كل المراحل' : d.stageLabel(k), style: TextStyle(fontWeight: FontWeight.w700, color: stageFilter == k ? Colors.white : navy)),
                selected: stageFilter == k, selectedColor: navy, backgroundColor: const Color(0xCCFFFFFF),
                onSelected: (_) => setState(() => stageFilter = k),
              ),
            ),
        ])),
      ],
      const SizedBox(height: 10),
      if (shown.isEmpty) const Padding(padding: EdgeInsets.only(top: 30), child: Empty('مفيش أعضاء')),
      for (final m in shown)
        GestureDetector(
          onTap: () => showCard(m),
          child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: cardDeco(),
          child: Row(children: [
            CircleAvatar(radius: 16, backgroundColor: navy, child: Text(((m['n'] ?? '') as String).isEmpty ? '' : ((m['n'] ?? '') as String).characters.first, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800))),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((m['n'] ?? '') as String, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ink)),
              Text('${widget.data.stageLabel((m['s'] ?? '') as String)} · ${m['r'] ?? 'member'} · ${m['code'] ?? ''}', style: const TextStyle(fontSize: 13, color: muted)),
            ])),
          ]),
        )),
    ]);
  }
}

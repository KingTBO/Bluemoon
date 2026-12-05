import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';

import '../brand/brand.g.dart';
import '../core/core.dart';
import '../core/import.dart' as imp;
import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import 'days.dart' show numTxt;
import 'me.dart' show MiTile, Chev;

// Import from another app, built like the web app's importSheet, zipSheet, importPreview and importDo (js/app.js).
// The file is read on the phone and never uploaded; a zip's password is only used to open it.

typedef PickedFile = ({String name, Uint8List bytes});

class Importer {
  /// Tests swap this to catch the file instead of opening the phone's save sheet. Returns false when nothing was saved.
  static Future<bool> Function(String name, Uint8List bytes, String mime) save = (name, bytes, mime) async =>
      await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: mime) != null;

  /// Tests swap this for a file of their own.
  static Future<PickedFile?> Function() pick = () async {
    final f = await FilePicker.pickFile(type: FileType.any);
    if (f == null) return null;
    return (name: f.name, bytes: await f.readAsBytes());
  };
}

/// What setup shows once a file came in: how many fasts, their hours, and the first one.
typedef ImpDone = ({int n, double hrs, int from});

const _mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _moLong = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/// "Sep 1, 2025" / "2025年9月1日"
String dayYear(int ms, bool zh) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return zh ? '${d.year}年${d.month}月${d.day}日' : '${_mo[d.month - 1]} ${d.day}, ${d.year}';
}

/// "September 2025" / "2025年9月"
String monthYear(int ms, bool zh) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return zh ? '${d.year}年${d.month}月' : '${_moLong[d.month - 1]} ${d.year}';
}

String _errText(String code, bool zh) => switch (code) {
  'format' => zh ? '在这个文件里没有找到带开始和结束时间的断食记录。' : 'I couldn’t find fasts with a start and an end time in that file.',
  'zip' => zh ? '在这个 zip 里没有找到断食记录。' : 'I couldn’t find fasts in that zip.',
  'big' => zh ? '文件太大了。' : 'That file is too large.',
  'read' => zh ? '无法读取这个文件。' : 'Couldn’t read that file.',
  _ => zh ? '这个文件无法读取。' : 'That file isn’t readable.',
};

bool _isZip(PickedFile f) => RegExp(r'\.zip$', caseSensitive: false).hasMatch(f.name) || (f.bytes.length > 3 && f.bytes[0] == 0x50 && f.bytes[1] == 0x4B && f.bytes[2] == 0x03 && f.bytes[3] == 0x04);

/// Swap the open sheet for the next one (the web app replaces the sheet's content).
void _next(BuildContext c, void Function(BuildContext root) open) {
  final nav = Navigator.of(c, rootNavigator: true), root = nav.context;
  nav.pop();
  open(root);
}

/// Me (and Days): the sheet that explains what can come in, with Choose a file.
void importSheet(BuildContext context, Store s, {String? err}) => showSheet(context, (c) => _ImportSheet(s: s, err: err));

/// Choose a file and read it. In setup ([onSetup]) the fasts come straight in and the step shows them.
Future<void> pickAndRead(BuildContext context, Store s, {void Function(ImpDone)? onSetup, BuildContext? sheet}) async {
  final f = await Importer.pick();
  if (f == null) return;
  if (!context.mounted) return;
  void open(void Function(BuildContext) next) => sheet != null && sheet.mounted ? _next(sheet, next) : next(context);
  if (f.bytes.length > 20 * 1048576) return open((c) => importSheet(c, s, err: _errText('big', Lang.of(c))));
  final res = _isZip(f) ? imp.fromZip(f.bytes) : imp.parse(utf8.decode(f.bytes, allowMalformed: true));
  open((c) => _got(c, s, res, f.bytes, onSetup));
}

void _got(BuildContext c, Store s, imp.ImpResult res, Uint8List bytes, void Function(ImpDone)? onSetup) {
  if (res.error == 'encrypted' || res.error == 'password') {
    showSheet(c, (cc) => _ZipSheet(s: s, bytes: bytes, wrong: res.error == 'password', onSetup: onSetup));
    return;
  }
  if (res.error != null) return importSheet(c, s, err: _errText(res.error!, Lang.of(c)));
  final p = imp.plan(res, s.fasts, s.cur?.start, s.del, DateTime.now().millisecondsSinceEpoch);
  if (onSetup != null && p.add.isNotEmpty) return _do(c, s, p, onSetup, null);
  showSheet(c, (cc) => _Preview(s: s, p: p, onSetup: onSetup));
}

/// Adds the fasts, checked again against the latest state so a double tap can never add them twice.
void _do(BuildContext c, Store s, imp.ImpPlan p, void Function(ImpDone)? onSetup, BuildContext? sheet) {
  final now = DateTime.now().millisecondsSinceEpoch;
  final q = imp.plan(imp.ImpResult(p.source, [for (final f in p.add) imp.ImpItem(id: f.id, start: f.start, end: f.end, goalH: f.goalH, feel: f.feel)], 0), s.fasts, s.cur?.start, s.del, now);
  if (q.add.isEmpty) {
    if (sheet != null && sheet.mounted) Navigator.of(sheet).pop();
    return;
  }
  s.addImported(q.add, now);
  final hrs = q.add.fold<double>(0, (a, f) => a + (isDone(f) ? (f.end! - f.start) / H : 0));
  final skipped = (p.dup + p.overlap + p.open + p.bad + p.future) + q.skipped;
  if (onSetup != null) {
    if (sheet != null && sheet.mounted) Navigator.of(sheet).pop();
    Haptics.play('success');
    onSetup((n: q.add.length, hrs: hrs.roundToDouble(), from: q.first!));
    return;
  }
  void show(BuildContext r) => showSheet(r, (cc) => _Result(s: s, n: q.add.length, hrs: hrs, ok: q.add.where(isDone).length, skipped: skipped, first: q.first!, last: q.last!));
  if (sheet != null && sheet.mounted) {
    final nav = Navigator.of(sheet, rootNavigator: true), root = nav.context;
    nav.pop();
    // the preview slides away (the dim goes with it), a short pause, then the result rises
    Timer(Duration(milliseconds: (MediaQuery.maybeDisableAnimationsOf(root) ?? false) ? 250 : 380), () {
      if (root.mounted) show(root);
    });
  } else {
    show(c);
  }
}

/// A row with a title and a grey line under it (the web app's .row .stack).
class _InfoRow extends StatelessWidget {
  final String title, sub;
  const _InfoRow(this.title, this.sub);
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 17, height: 1.3, color: pal.label)),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrNote extends StatelessWidget {
  final String text;
  const _ErrNote(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
    child: Semantics(liveRegion: true, child: Text(text, key: const ValueKey('impErr'), style: TextStyle(fontSize: 15, height: 1.4, color: Palette.of(context).red))),
  );
}

class _ImportSheet extends StatelessWidget {
  final Store s;
  final String? err;
  const _ImportSheet({required this.s, this.err});
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Import from another app', '从其他应用导入'), lede: l('Bring your past fasts with you. The file is read on this phone and never uploaded.', '把过去的断食记录带过来。文件只在这台手机上读取，不会上传。')),
        Group(
          children: [
            _InfoRow('Zero', l('Download your data from Zero, then choose the zip.', '在 Zero 里下载你的数据，然后选择 zip 文件。')),
            _InfoRow(l('Other apps', '其他应用'), l('A CSV or JSON file with a start and an end time for each fast.', '包含每次断食开始和结束时间的 CSV 或 JSON 文件。')),
            _InfoRow(l('Bluemoon backup', '轻伴备份'), l('Brings back each fast’s start, end and goal. Your plan, settings and health answers are not restored.', '恢复每次断食的开始、结束和目标，不会恢复计划、设置和健康回答。')),
          ],
        ),
        if (err != null) _ErrNote(err!),
        Btn(l('Choose a file', '选择文件'), key: const ValueKey('impChoose'), onTap: () => pickAndRead(context, s, sheet: context)),
        Btn(l('Cancel', '取消'), sec: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// Zero's zip has a password, in the email that came with the download.
class _ZipSheet extends StatefulWidget {
  final Store s;
  final Uint8List bytes;
  final bool wrong;
  final void Function(ImpDone)? onSetup;
  const _ZipSheet({required this.s, required this.bytes, required this.wrong, this.onSetup});
  @override
  State<_ZipSheet> createState() => _ZipSheetState();
}

class _ZipSheetState extends State<_ZipSheet> {
  final _in = TextEditingController();
  late bool wrong = widget.wrong;
  bool busy = false;

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_in.text.isEmpty || busy) return;
    setState(() => busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 16)); // let "Unlock" dim before the work
    final res = imp.fromZip(widget.bytes, _in.text);
    if (!mounted) return;
    if (res.error == 'password' || res.error == 'encrypted') {
      Haptics.play('nope');
      return setState(() {
        busy = false;
        wrong = true;
      });
    }
    _next(context, (c) => _got(c, widget.s, res, widget.bytes, widget.onSetup));
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Enter the password', '输入密码'), lede: l('It’s in the email with your download.', '密码在随下载一起发来的邮件里。')),
        Group(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Text(l('Password', '密码'), style: TextStyle(fontSize: 17, color: pal.label)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CupertinoTextField(
                      key: const ValueKey('zipPw'),
                      controller: _in,
                      autofocus: true,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.go,
                      onSubmitted: (_) => _go(),
                      onChanged: (_) => setState(() {}),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 17, color: pal.label),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (wrong) _ErrNote(l('That password didn’t work.', '这个密码不对。')),
        Btn(l('Unlock', '解锁'), key: const ValueKey('zipGo'), onTap: busy || _in.text.isEmpty ? null : _go),
        Btn(l('Cancel', '取消'), sec: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// Ready to import: what the file holds, and nothing is added until Add.
class _Preview extends StatelessWidget {
  final Store s;
  final imp.ImpPlan p;
  final void Function(ImpDone)? onSetup;
  const _Preview({required this.s, required this.p, this.onSetup});
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    final n = p.add.length, ok = p.add.where(isDone).length;
    final skip = [
      if (p.dup > 0) l('${p.dup} already in Bluemoon', '${p.dup} 次已在轻伴里'),
      if (p.overlap > 0) l('${p.overlap} overlap${p.overlap > 1 ? '' : 's'} a fast you have', '${p.overlap} 次与已有记录重叠'),
      if (p.open > 0) l('${p.open} still running', '${p.open} 次仍在进行'),
      if (p.bad + p.future > 0) l('${p.bad + p.future} with unusable times', '${p.bad + p.future} 次时间无效'),
    ];
    Widget row(String a, String b, String k) => ValueRow(a, value: b, key: ValueKey(k));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Ready to import', '准备导入'), lede: l('From ${_src(p.source, false)}. Nothing is added until you confirm.', '来自 ${_src(p.source, true)}。确认之前不会添加任何内容。')),
        Group(
          children: [
            row(l('New fasts', '新增断食'), '$n', 'impN'),
            if (n > 0) row(l('Dates', '日期范围'), '${dayYear(p.first!, zh)} – ${dayYear(p.last!, zh)}', 'impDates'),
            if (n > 0) row(l('Reached the goal', '达成目标'), '$ok', 'impOk'),
            if (skip.isNotEmpty) _InfoRow(l('Skipped', '已跳过'), skip.join(' · ')),
          ],
        ),
        if (n == 0) Note(l('There is nothing new in this file.', '这个文件里没有新的记录。')),
        Btn(n > 0 ? l('Add $n fasts', '添加 $n 次断食') : l('Nothing to add', '没有可添加的内容'), key: const ValueKey('impDo'), onTap: n > 0 ? () => _do(context, s, p, onSetup, context) : null),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Pressable(
            scale: .97,
            onTap: () => pickAndRead(context, s, onSetup: onSetup, sheet: context),
            child: SizedBox(
              height: 44,
              child: Center(child: Text(l('Choose another file', '换一个文件'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: pal.link))),
            ),
          ),
        ),
        Btn(l('Cancel', '取消'), sec: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// The result (Tengbo picked option B on the web): a green check draws, and as it lands the success haptic plays and the
/// title, the number, the details and the buttons arrive one after another. The buttons take taps only once they are there.
class _Result extends StatefulWidget {
  final Store s;
  final int n, ok, skipped, first, last;
  final double hrs;
  const _Result({required this.s, required this.n, required this.hrs, required this.ok, required this.skipped, required this.first, required this.last});
  @override
  State<_Result> createState() => _ResultState();
}

class _ResultState extends State<_Result> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  bool _buzzed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!c.isAnimating && c.value == 0) {
      final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      c.addListener(() {
        // the check lands at 1000 ms (300 ms with Reduce Motion): the haptic plays once
        if (!_buzzed && c.value * 2400 >= (reduce ? 300 : 1000)) {
          _buzzed = true;
          Haptics.play('success');
        }
      });
      if (reduce) {
        c.value = 1;
        Future<void>.delayed(const Duration(milliseconds: 300), () {
          if (mounted && !_buzzed) {
            _buzzed = true;
            Haptics.play('success');
          }
        });
      } else {
        c.forward();
      }
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  /// 0..1 of a part that starts at [ms] and takes [len] (the timeline is 2400 ms).
  double _at(double ms, double len) => ((c.value * 2400 - ms) / len).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), w = widget;
    String l(String en, String z) => zh ? z : en;
    final green = pal.dark ? const Color(0xFF30D158) : const Color(0xFF34C759);
    const land = 1000.0, t0 = 200.0;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        Widget stg(double ms, Widget child) {
          final k = _at(ms, 550), e = const Cubic(.2, 1, .3, 1).transform(k);
          return Opacity(opacity: Curves.ease.transform(_at(ms, 400)), child: Transform.translate(offset: Offset(0, 8 * (1 - e)), child: child));
        }

        final count = (w.n * (1 - math.pow(1 - _at(land, 600), 3))).round();
        final hrsNow = w.hrs * (1 - math.pow(1 - _at(land + 150, 900), 3));
        final ready = c.value * 2400 >= land + 400;
        Widget fact(String b, String sp, String k) => Expanded(
          child: Container(
            key: ValueKey(k),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                Text(b, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()])),
                Text(sp, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: pal.label2)),
              ],
            ),
          ),
        );
        return Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 12),
                child: Center(
                  child: SizedBox(
                    key: const ValueKey('impCheck'),
                    width: 56,
                    height: 56,
                    child: CustomPaint(painter: _Check(ring: _at(t0, 450), disc: Curves.easeOutBack.transform(_at(t0 + 300, 300)), tick: _at(t0 + 500, 320), green: green)),
                  ),
                ),
              ),
              stg(land, Text(l('Import complete', '导入完成'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: pal.label2))),
              stg(
                land,
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 6), // 14 less the web app's -8 pt pull of the line under it
                  child: Text(
                    '${c.isCompleted || (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? w.n : count}',
                    key: const ValueKey('impBig'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 48, fontWeight: FontWeight.w600, height: 1.05, letterSpacing: -1, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                ),
              ),
              stg(
                land + 150,
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Text(l(w.n == 1 ? 'fast added to Days' : 'fasts added to Days', '次断食已添加到“日子”'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: pal.label2)),
                ),
              ),
              stg(
                land + 150,
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Row(
                    children: [
                      fact(numTxt(c.isCompleted ? w.hrs : hrsNow), l('Hours fasted', '小时断食'), 'impHrs'),
                      const SizedBox(width: 8),
                      fact('${w.ok}', l('Reached the goal', '达成目标'), 'impOkN'),
                      const SizedBox(width: 8),
                      fact('${w.skipped}', l('Skipped', '已跳过'), 'impSkip'),
                    ],
                  ),
                ),
              ),
              stg(
                land + 280,
                Note(l(
                  'Covers ${dayYear(w.first, zh)} – ${dayYear(w.last, zh)}. Skipped fasts were already in Bluemoon, overlapped one you have, or had unusable times.',
                  '时间范围：${dayYear(w.first, zh)} – ${dayYear(w.last, zh)}。已跳过的记录要么已在轻伴里，要么与已有记录重叠，要么时间无效。',
                )),
              ),
              stg(
                land + 400,
                IgnorePointer(
                  ignoring: !ready,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Btn(l('Done', '完成'), key: const ValueKey('impDone'), onTap: () => Navigator.of(context).pop()),
                      Btn(l('See in Days', '在“日子”里查看'), key: const ValueKey('impSeeDays'), sec: true, onTap: () {
                        Navigator.of(context).pop();
                        w.s.goTab?.call(1);
                      }),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The green check (the web app's IMPCK): a ring draws, the disc pops in, then the tick draws.
class _Check extends CustomPainter {
  final double ring, disc, tick;
  final Color green;
  const _Check({required this.ring, required this.disc, required this.tick, required this.green});
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 56);
    if (ring > 0) {
      canvas.drawArc(Rect.fromCircle(center: const Offset(28, 28), radius: 26), -math.pi / 2, 2 * math.pi * ring, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = green);
    }
    if (disc > 0) {
      canvas.save();
      canvas.translate(28, 28);
      canvas.scale(.7 + .3 * disc);
      canvas.drawCircle(Offset.zero, 27, Paint()..color = green.withValues(alpha: disc.clamp(0.0, 1.0)));
      canvas.restore();
    }
    if (tick > 0) {
      final path = Path()
        ..moveTo(16.5, 29.5)
        ..lineTo(24.5, 37.5)
        ..lineTo(39.5, 20.5);
      final m = path.computeMetrics().first;
      canvas.drawPath(m.extractPath(0, m.length * tick), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFFFFFFF));
    }
  }

  @override
  bool shouldRepaint(_Check o) => o.ring != ring || o.disc != disc || o.tick != tick || o.green != green;
}

/// Setup's "Where do I find my file?"
void whereSheet(BuildContext context) => showSheet(context, (c) {
  final zh = Lang.of(c), pal = Palette.of(c);
  String l(String en, String z) => zh ? z : en;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetHead(l('Where to find your file', '去哪里找文件')),
      Group(
        children: [
          _InfoRow('Zero', l('Me → Settings → My Data → Download My Data. Zero emails you a zip within 48 hours, with its password in the email.', '我 → 设置 → 我的数据 → 下载我的数据。Zero 会在 48 小时内把 zip 发到你的邮箱，密码就在邮件里。')),
          _InfoRow(l('Other apps', '其他应用'), l('A CSV or JSON file with a start and an end time for each fast.', '包含每次断食开始和结束时间的 CSV 或 JSON 文件。')),
        ],
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Text(l('No file yet? Carry on. You can bring it in later from Days or Me.', '还没有文件？先继续，之后可以在“日子”或“我”里导入。'), style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2)),
      ),
      Btn(l('Done', '完成'), onTap: () => Navigator.of(c).pop()),
    ],
  );
});

const expD = 'M12 15V4M7.5 8.5 12 4l4.5 4.5M5 20h14';
const impD = 'M12 4v11M7.5 10.5 12 15l4.5-4.5M5 20h14';

/// Me, Export my fasts (the web app's exportSheet): a spreadsheet of the finished fasts, or everything as a backup file.
/// Both are made on the phone; the phone's own save sheet picks where they go.
void exportSheet(BuildContext context, Store s) => showSheet(context, (c) => _ExportSheet(s: s));

class _ExportSheet extends StatelessWidget {
  final Store s;
  const _ExportSheet({required this.s});

  Future<void> _save(BuildContext c, String name, String text, String mime) async {
    final zh = Lang.of(c);
    bool ok;
    try {
      ok = await Importer.save(name, Uint8List.fromList(utf8.encode(text)), mime);
    } catch (_) {
      if (c.mounted) Toast.show(c, zh ? '导出失败。' : 'Couldn’t export.');
      return;
    }
    if (!ok || !c.mounted) return;
    Haptics.play('success');
    Timer(const Duration(milliseconds: 250), () {
      if (c.mounted) Navigator.of(c).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    final n = s.fasts.where((f) => f.end != null && f.end! > f.start).length;
    final day = dayKey(DateTime.now().millisecondsSinceEpoch);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          l('Export my fasts', '导出我的记录'),
          lede: n > 0 ? l('Choose a file to save. It is made on this phone and never uploaded.', '选择要保存的文件。文件在手机上生成，不会上传。') : l('There are no finished fasts to export yet.', '还没有已完成的断食可以导出。'),
        ),
        Group(
          children: [
            _FileRow(
              key: const ValueKey('expCsv'),
              title: l('Spreadsheet (CSV)', '表格（CSV）'),
              sub: l('One line per fast: start, end, hours and goal. Opens in Excel, Numbers and Google Sheets.', '每次断食一行：开始、结束、时长和目标。可用 Excel、Numbers 和 Google 表格打开。'),
              onTap: n > 0 ? () => _save(context, 'bluemoon-fasts-$day.csv', imp.toCsv(s.fasts), 'text/csv') : null,
            ),
            _FileRow(
              key: const ValueKey('expJson'),
              title: l('Backup file (JSON)', '备份文件（JSON）'),
              sub: l('Everything saved on this phone, including your health answers and weight, so keep it private.', '保存在这台手机上的全部内容，包括健康回答和体重，请妥善保管。'),
              onTap: () => _save(context, 'bluemoon-fasts-$day.json', const JsonEncoder.withIndent('  ').convert(s.toJson()), 'application/json'),
            ),
          ],
        ),
        Note(
          l('Importing a backup brings back each fast’s start, end and goal. Your plan, settings and health answers are not restored. Sign in to back up everything.', '导入备份会恢复每次断食的开始、结束和目标，不会恢复计划、设置和健康回答。登录后可备份全部。'),
          size: 13,
        ),
        Btn(l('Cancel', '取消'), sec: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// A row with a grey tile, a title, a grey line under it and a chevron (the web app's .row with .stack); dimmed when off.
class _FileRow extends StatelessWidget {
  final String title, sub;
  final VoidCallback? onTap;
  const _FileRow({super.key, required this.title, required this.sub, this.onTap});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          const MiTile(expD, 'grey'),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 17, height: 1.3, color: pal.label)),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Chev(),
        ],
      ),
    );
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: onTap == null ? Opacity(opacity: .4, child: row) : Pressable(scale: 1, onTap: onTap!, child: row),
    );
  }
}


/// The app's own backup still says 'Lightly' inside (the web app's import names it so); show today's name instead.
String _src(String source, bool zh) => source == 'Lightly' ? (zh ? Brand.nameZh : Brand.nameEn) : source;

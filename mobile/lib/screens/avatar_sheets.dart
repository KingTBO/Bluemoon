// The profile picture, built like the web app's (js/app.js avatarBtn, avatarSheet, cropSheet; js/avatars.js): a Google account's
// own photo, one of the sky pictures, or a photo from the phone, moved and scaled under a circle and kept as a small JPEG in the
// saved data, so it works offline and rides along in the backup. Every part of it works signed out.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';

import '../core/avatar.dart';
import '../core/jpeg.dart';
import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/avatars.dart';
import '../core/edition.dart';
import '../ui/icons.dart';
import '../ui/ph.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/spring_look.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import 'me.dart' show Chev;

const _personD = 'c 12 9 3.6|M5 20a7 7 0 0 1 14 0';
const _cameraD = 'M4 8.5A2.5 2.5 0 0 1 6.5 6h1.6l1.4-2h5l1.4 2h1.6A2.5 2.5 0 0 1 20 8.5v8a2.5 2.5 0 0 1-2.5 2.5h-11A2.5 2.5 0 0 1 4 16.5z|c 12 12.5 3.3';
const _lockBodyD = 'M7.5 10.5h9A2.5 2.5 0 0 1 19 13v5a2.5 2.5 0 0 1-2.5 2.5h-9A2.5 2.5 0 0 1 5 18v-5a2.5 2.5 0 0 1 2.5-2.5z';
const _lockArcD = 'M8 10.5V8a4 4 0 0 1 8 0v2.5';

class AvatarPics {
  /// Tests swap this for a picture of their own instead of opening the phone's photo picker.
  static Future<Uint8List?> Function() pick = () async {
    final f = await FilePicker.pickFile(type: FileType.image);
    return f == null ? null : await f.readAsBytes();
  };
}

Color _blue(Palette p) => p.dark ? const Color(0xFF0A84FF) : const Color(0xFF0062D9);

/// What the Me card shows for this person now.
AvatarPick avatarNow(Store s) {
  final a = s.cloud.auth;
  final key = a == null ? null : (a.uid.isNotEmpty ? a.uid : a.email);
  return chooseAvatar(s.avatar, key: key, photo: a?.photo, done: s.fasts.length);
}

/// A saved photo's bytes, decoded once (the data URL is the same until the photo changes).
final _memo = <String, Uint8List>{};
Uint8List _bytesOf(String d) => _memo.putIfAbsent(d, () {
      if (_memo.length > 4) _memo.clear();
      return base64Decode(d.substring(d.indexOf(',') + 1));
    });

String _googleUrl(String u) => u.replaceAll(RegExp(r'=s\d+(-c)?$'), '=s256-c');

/// The picture in its circle, filling [size]: a photo, the Google photo, a sky picture or the plain person.
class AvatarView extends StatelessWidget {
  final AvatarPick pick;
  final double size;
  final String fallback; // the sky picture to show when a photo can't be read (the account's default), or '' for the person
  final String? photo; // the Google account's photo address
  const AvatarView(this.pick, {super.key, required this.size, this.fallback = '', this.photo});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    final person = Center(child: LineIcon(Ph.cn(Ph.user, _personD), size: size * 40 / 72, stroke: 1.6, color: pal.label2));
    Widget bad() => fallback.isEmpty ? person : SkyAvatar(fallback, size: size);
    final Widget child = switch (pick.t) {
      'photo' => Image.memory(_bytesOf(pick.d!), fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (c, e, st) => bad()),
      'google' => photo == null ? bad() : Image.network(_googleUrl(photo!), fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (c, e, st) => bad()),
      'icon' => SkyAvatar(pick.id, size: size),
      _ => person,
    };
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
      child: child,
    );
  }
}

/// The Me card's picture (the web app's .avw): 72 points, with the small camera mark, and a tap opens Profile picture.
class AvatarButton extends StatelessWidget {
  final Store s;
  const AvatarButton({super.key, required this.s});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    final sl = SpringLook.of(context); // 轻伴's 节后轻断季: the camera mark is seal red, on the paper
    final a = s.cloud.auth, pick = avatarNow(s);
    final fallback = a == null ? '' : avatarDefault(a.uid.isNotEmpty ? a.uid : a.email);
    return Semantics(
      button: true,
      label: zh ? '更换头像' : 'Change profile picture',
      excludeSemantics: true,
      child: Pressable(
        key: const ValueKey('meAvBtn'),
        scale: .94,
        onTap: () => avatarSheet(context, s),
        child: SizedBox(
          width: 72,
          height: 72,
          child: Stack(clipBehavior: Clip.none, children: [
            AvatarView(pick, key: const ValueKey('meAvatar'), size: 72, fallback: fallback, photo: a?.photo),
            Positioned(
              right: -3,
              bottom: -3,
              child: Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                // the 24-point mark with a 2-point ring of the card's colour around it
                decoration: BoxDecoration(color: sl?.paper ?? pal.card, shape: BoxShape.circle),
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: sl?.cut ?? pal.tint, shape: BoxShape.circle),
                  child: LineIcon(Ph.cn(Ph.camera, _cameraD), size: 13, stroke: 2, color: sl == null ? pal.onTint : const Color(0xFFFFFFFF)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------- Profile picture ----------
void avatarSheet(BuildContext context, Store s) => showSheet(context, (c) => _AvatarSheet(s: s));

class _AvatarSheet extends StatelessWidget {
  final Store s;
  const _AvatarSheet({required this.s});

  void _set(BuildContext context, Map<String, dynamic>? v) {
    s.set(() => s.avatar = v);
    Navigator.of(context).pop();
  }

  Future<void> _photo(BuildContext context) async {
    final zh = Lang.of(context);
    final nav = Navigator.of(context), host = nav.context;
    final bytes = await AvatarPics.pick();
    if (bytes == null || !context.mounted) return;
    final img = await _load(bytes);
    if (!context.mounted) return;
    if (img == null) return Toast.show(context, zh ? '这张照片打不开。' : 'Couldn’t open that photo.');
    nav.pop();
    if (host.mounted) showSheet(host, (c) => _Crop(s: s, img: img));
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    final cur = avatarNow(s), done = s.fasts.length, au = s.cloud.auth;
    Widget tile(AvatarInfo a) {
      final lk = avatarLocked(a.id, done), sel = cur.t == 'icon' && cur.id == a.id;
      Widget pic = SkyAvatar(a.id, size: 72);
      if (lk) {
        pic = Opacity(
          opacity: .35,
          child: ColorFiltered(
            colorFilter: const ColorFilter.matrix([.2126, .7152, .0722, 0, 0, .2126, .7152, .0722, 0, 0, .2126, .7152, .0722, 0, 0, 0, 0, 0, 1, 0]),
            child: pic,
          ),
        );
      }
      return Semantics(
        button: true,
        selected: sel,
        label: l(a.en, a.zh) + (lk ? l(', locked', '，未解锁') : ''),
        excludeSemantics: true,
        child: Pressable(
          key: ValueKey('avt-${a.id}'),
          scale: .92,
          onTap: () {
            if (lk) {
              Toast.show(context, zh ? '完成 ${a.unlock} 次断食后解锁${a.zh}。' : '${a.en} unlocks after ${a.unlock} fasts.');
              return;
            }
            Haptics.play('select');
            _set(context, {'t': 'icon', 'id': a.id});
          },
          child: CustomPaint(
            foregroundPainter: sel ? _Ring(_blue(pal)) : null,
            child: SizedBox.square(
              dimension: 72,
              child: Stack(children: [
                pic,
                if (lk)
                  Center(
                    child: SizedBox.square(
                      dimension: 22,
                      child: Stack(children: [
                        if (isChina)
                          LineIcon(Ph.lock, size: 22, fill: true, color: pal.label2)
                        else ...[
                          LineIcon(_lockBodyD, size: 22, stroke: 2, fill: true, color: pal.label2),
                          LineIcon(_lockArcD, size: 22, stroke: 2, color: pal.label2),
                        ],
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
    }

    Widget row(String k, Widget lead, String label, {Widget? end, Color? color, required VoidCallback onTap}) => Semantics(
          button: true,
          child: Pressable(
            key: ValueKey(k),
            scale: 1,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  lead,
                  if (lead is! SizedBox) const SizedBox(width: 12),
                  Expanded(child: Text(label, style: TextStyle(fontSize: 17, height: 1.3, color: color ?? pal.label))),
                  ?end,
                ]),
              ),
            ),
          ),
        );

    final list = avatarList;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Profile picture', '头像')),
        // three to a row, each centred in its third (the web app's .av-grid)
        Padding(
          key: const ValueKey('avGrid'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          child: Column(children: [
            for (var r = 0; r * 3 < list.length; r++) ...[
              if (r > 0) const SizedBox(height: 16),
              Row(children: [
                for (var c = 0; c < 3; c++) Expanded(child: Center(child: r * 3 + c < list.length ? tile(list[r * 3 + c]) : const SizedBox())),
              ]),
            ],
          ]),
        ),
        Group(children: [
          if (au?.photo != null)
            row(
              'avGoogle',
              Container(
                width: 30,
                height: 30,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
                child: Image.network(_googleUrl(au!.photo!), fit: BoxFit.cover, errorBuilder: (c, e, st) => const SizedBox()),
              ),
              l('Google photo', 'Google 头像'),
              end: cur.t == 'google' ? LineIcon(LineIcon.check, size: 20, stroke: 2, color: _blue(pal)) : null,
              onTap: () {
                Haptics.play('select');
                _set(context, {'t': 'google'});
              },
            ),
          row('avPhotos', LineIcon(Ph.cn(Ph.images, _cameraD), size: 22, stroke: 1.7, color: pal.label2), l('Choose from photos', '从相册选择'), end: const Chev(), onTap: () => _photo(context)),
          if (cur.t == 'photo') row('avRemove', const SizedBox(), l('Remove photo', '移除照片'), color: pal.red, onTap: () => _set(context, null)),
        ]),
      ],
    );
  }
}

/// The chosen picture's blue ring, 3 points out from its edge (the web app's box-shadow: 0 0 0 3px bg, 0 0 0 5.5px blue).
class _Ring extends CustomPainter {
  final Color c;
  _Ring(this.c);
  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(
        size.center(Offset.zero),
        size.width / 2 + 4.25,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
  @override
  bool shouldRepaint(_Ring o) => o.c != c;
}

/// A photo from the phone, upright, at most 1024 points on its short side (enough for 4 x zoom on the 256-point square).
Future<ui.Image?> _load(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final img = (await codec.getNextFrame()).image;
    final short = math.min(img.width, img.height);
    if (short <= 1024) return img;
    final k = 1024 / short, w = (img.width * k).round(), h = (img.height * k).round();
    final rec = ui.PictureRecorder();
    Canvas(rec).drawImageRect(img, Offset.zero & Size(img.width.toDouble(), img.height.toDouble()), Offset.zero & Size(w.toDouble(), h.toDouble()), Paint()..filterQuality = FilterQuality.high);
    final small = await rec.endRecording().toImage(w, h);
    img.dispose();
    return small;
  } catch (_) {
    return null;
  }
}

// ---------- Move and scale ----------
class _Crop extends StatefulWidget {
  final Store s;
  final ui.Image img;
  const _Crop({required this.s, required this.img});
  @override
  State<_Crop> createState() => _CropState();
}

class _CropState extends State<_Crop> {
  // zoom, and how far the photo's centre sits from the square's centre, in the square's 256 pixels
  final _at = ValueNotifier<({double zoom, double ox, double oy})>((zoom: 1, ox: 0, oy: 0));
  double _zoom0 = 1;
  bool _busy = false;

  void _move({double? zoom, double dx = 0, double dy = 0}) {
    final a = _at.value, w = widget.img.width.toDouble(), h = widget.img.height.toDouble();
    final f = avatarFit(w, h, zoom ?? a.zoom, a.ox + dx, a.oy + dy);
    _at.value = (zoom: f.zoom, ox: f.ox, oy: f.oy);
  }

  @override
  void dispose() {
    _at.dispose();
    widget.img.dispose();
    super.dispose();
  }

  Future<void> _use() async {
    if (_busy) return;
    _busy = true;
    final a = _at.value, img = widget.img;
    final f = avatarFit(img.width.toDouble(), img.height.toDouble(), a.zoom, a.ox, a.oy);
    final rec = ui.PictureRecorder(), c = Canvas(rec), sq = Offset.zero & const Size(avatarPx + 0.0, avatarPx + 0.0);
    c.drawRect(sq, Paint()..color = const Color(0xFFFFFFFF));
    c.drawImageRect(img, Offset.zero & Size(img.width.toDouble(), img.height.toDouble()), Rect.fromLTWH(f.x, f.y, f.dw, f.dh), Paint()..filterQuality = FilterQuality.high);
    final out = await rec.endRecording().toImage(avatarPx, avatarPx);
    final px = await out.toByteData(format: ui.ImageByteFormat.rawRgba);
    out.dispose();
    if (px == null || !mounted) return;
    final jpg = encodeJpeg(px.buffer.asUint8List(), avatarPx, avatarPx, quality: 86);
    Haptics.play('success');
    widget.s.set(() => widget.s.avatar = {'t': 'photo', 'd': 'data:image/jpeg;base64,${base64Encode(jpg)}'});
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Move and scale', '移动和缩放')),
        Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 16),
            child: Semantics(
              image: true,
              label: l('Your photo. Drag to move.', '你的照片，拖动可移动。'),
              child: GestureDetector(
                key: const ValueKey('avCrop'),
                onScaleStart: (_) => _zoom0 = _at.value.zoom,
                onScaleUpdate: (d) => _move(zoom: d.pointerCount > 1 ? _zoom0 * d.scale : null, dx: d.focalPointDelta.dx, dy: d.focalPointDelta.dy),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox.square(
                    dimension: avatarPx + 0.0,
                    child: RepaintBoundary(child: CustomPaint(painter: _CropPainter(widget.img, _at, pal.fill))),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: ValueListenableBuilder(
              valueListenable: _at,
              builder: (context, a, _) => Semantics(
                label: l('Zoom', '缩放'),
                child: CupertinoSlider(key: const ValueKey('avZoom'), value: a.zoom, min: 1, max: 4, activeColor: pal.tint, onChanged: (v) => _move(zoom: v)),
              ),
            ),
          ),
        ),
        Btn(l('Use photo', '使用照片'), key: const ValueKey('avUse'), onTap: _use),
      ],
    );
  }
}

/// The photo where the square shows it, with the world outside the circle darkened (the web app's .crop .cm).
class _CropPainter extends CustomPainter {
  final ui.Image img;
  final ValueNotifier<({double zoom, double ox, double oy})> at;
  final Color bg;
  _CropPainter(this.img, this.at, this.bg) : super(repaint: at);
  @override
  void paint(Canvas canvas, Size size) {
    final a = at.value, k = size.width / avatarPx;
    final f = avatarFit(img.width.toDouble(), img.height.toDouble(), a.zoom, a.ox, a.oy);
    final box = Offset.zero & size;
    canvas.drawRect(box, Paint()..color = bg);
    canvas.drawImageRect(img, Offset.zero & Size(img.width.toDouble(), img.height.toDouble()), Rect.fromLTWH(f.x * k, f.y * k, f.dw * k, f.dh * k), Paint()..filterQuality = FilterQuality.medium);
    final out = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(box)
      ..addOval(Rect.fromCircle(center: box.center, radius: size.width / 2));
    canvas.drawPath(out, Paint()..color = const Color(0x80000000));
    canvas.drawRect(box.deflate(.5), Paint()
      ..color = const Color(0x14FFFFFF)
      ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_CropPainter o) => o.img != img || o.bg != bg;
}

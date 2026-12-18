// The profile picture (the web app's js/avatars.js and avatarSheet/cropSheet): which picture shows, the crop maths against the
// web app's own answers, and the sheets: a sky picture, a locked one, a photo moved, scaled and kept as a JPEG, and Remove photo.
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fasting_app/core/avatar.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/jpeg.dart';
import 'package:fasting_app/screens/avatar_sheets.dart';
import 'package:fasting_app/ui/avatars.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show openMe, k, r, near, step, tapK;

Uint8List photo(int w, int h) {
  final px = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    final x = i % w, y = i ~/ w;
    px[i * 4] = x * 255 ~/ w;
    px[i * 4 + 1] = y * 255 ~/ h;
    px[i * 4 + 2] = 160;
    px[i * 4 + 3] = 255;
  }
  return encodeJpeg(px, w, h);
}

void main() {
  test('which picture shows, and the crop, give the web app’s answers', () {
    // node -e "require('./js/avatars.js')..." with the same inputs
    const fits = [[4032, 3024, 1, 0, 0], [3024, 4032, 2.5, 300, -900], [500, 500, 7, 40, 40], [1200, 300, 1.3, -2000, 10], [300, 1200, .5, 5, 5]];
    const web = [
      [1, 0.08465608465608465, 341.3333333333333, 256, 0, 0, -42.66666666666666, 0],
      [2.5, 0.21164021164021163, 640, 853.3333333333333, 192, -298.66666666666663, 0, -597.3333333333333],
      [4, 2.048, 1024, 1024, 40, 40, -344, -344],
      [1.3, 1.1093333333333335, 1331.2000000000003, 332.80000000000007, -537.6000000000001, 10, -1075.2000000000003, -28.400000000000034],
      [1, 0.8533333333333334, 256, 1024, 0, 5, 0, -379],
    ];
    for (var i = 0; i < fits.length; i++) {
      final a = fits[i], f = avatarFit(a[0] + 0.0, a[1] + 0.0, a[2] + 0.0, a[3] + 0.0, a[4] + 0.0);
      final got = [f.zoom, f.scale, f.dw, f.dh, f.ox, f.oy, f.x, f.y];
      for (var j = 0; j < 8; j++) {
        expect(got[j], closeTo(web[i][j], 1e-9), reason: 'fit $i value $j');
      }
    }
    expect([for (final k in ['u1', 'a-b-c', 'tb@example.com', '9f1c2e3d-0000-4a4a-9999-123456789abc', '']) avatarDefault(k)], ['stars', 'stars', 'star', 'sunrise', 'crescent']);
    String c(Map<String, dynamic>? saved, String? key, String? ph, int done) {
      final p = chooseAvatar(saved, key: key, photo: ph, done: done);
      return [p.t, ?p.id, ?p.d].join(':');
    }

    expect(c(null, null, null, 0), 'none');
    expect(c({'t': 'icon', 'id': 'tea'}, null, null, 0), 'icon:tea', reason: 'signed out, a picked picture still shows');
    expect(c({'t': 'icon', 'id': 'eclipse'}, 'u1', null, 0), 'icon:eclipse', reason: 'Eclipse is open from the start (6 Dec 2026)');
    expect(avatarDefaults, isNot(contains('eclipse')), reason: 'defaults stay as they were');
    expect(c({'t': 'google'}, 'u2', 'p', 0), 'google');
    expect(c({'t': 'google'}, 'u2', null, 0), 'icon:lantern', reason: 'no Google photo any more');
    expect(c(null, 'u3', 'p', 0), 'google', reason: 'a Google account starts with its own photo');
    expect(c({'t': 'photo', 'd': 'data:x'}, null, null, 0), 'photo:data:x');
    expect(c({'t': 'icon', 'id': 'nope'}, 'u4', null, 0), 'icon:drop');
  });

  testWidgets('Me’s picture opens Profile picture; a sky picture is kept; Eclipse is open from the start', (t) async {
    final s = await openMe(t);
    expect(find.byType(AvatarView), findsOneWidget);
    // the camera mark sits on the picture's lower right, 3 points out
    final av = r(t, 'meAvatar'), btn = r(t, 'meAvBtn');
    near(btn.left, av.left, 'button = picture, left');
    near(av.width, 72, 'picture size');
    await tapK(t, 'meAvBtn', 800);
    expect(find.text('Profile picture'), findsOneWidget);
    expect(find.text('Choose from photos'), findsOneWidget);
    expect(k('avRemove'), findsNothing, reason: 'no photo yet');
    // three to a row, each centred in its third of the sheet
    final w = t.getSize(find.byType(CupertinoApp)).width;
    for (var i = 0; i < 9; i++) {
      final id = avatarIds[i].$1, tile = r(t, 'avt-$id');
      near(tile.width, 72, '$id size');
      near(tile.center.dx, 16 + (w - 32) / 6 * (2 * (i % 3) + 1), '$id centred in its third');
    }
    near(r(t, 'avt-crescent').top, r(t, 'avt-sunrise').top, 'a row lines up');
    near(r(t, 'avt-star').top - r(t, 'avt-crescent').bottom, 16, 'rows 16 apart');
    // no picture is locked any more: no lock on Eclipse at 3 fasts
    expect(find.descendant(of: k('avt-eclipse'), matching: find.byType(ColorFiltered)), findsNothing);
    expect(s.avatar, isNull);
    await tapK(t, 'avt-tea', 800);
    expect(s.avatar, {'t': 'icon', 'id': 'tea'});
    expect(find.text('Profile picture'), findsNothing, reason: 'the sheet closed');
    expect(t.widget<AvatarView>(find.byType(AvatarView)).pick.id, 'tea');
  });

  testWidgets('a photo is moved and scaled under the circle, kept as a 256 x 256 JPEG, and can be removed', (t) async {
    final s = await openMe(t);
    final pic = photo(600, 400);
    AvatarPics.pick = () async => pic;
    await tapK(t, 'meAvBtn', 800);
    await t.runAsync(() async {
      await t.tap(k('avPhotos'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await step(t, 800);
    expect(find.text('Move and scale'), findsOneWidget);
    final crop = r(t, 'avCrop');
    near(crop.width, 256, 'the square');
    near(crop.center.dx, t.getSize(find.byType(CupertinoApp)).width / 2, 'centred');
    // drag the photo and zoom in with the slider
    await t.drag(k('avCrop'), const Offset(-60, 0));
    await step(t, 200);
    final slider = r(t, 'avZoom');
    await t.tapAt(Offset(slider.left + slider.width * .5, slider.center.dy));
    await step(t, 300);
    await t.runAsync(() async {
      await t.tap(k('avUse'));
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await step(t, 800);
    expect(s.avatar?['t'], 'photo');
    final d = s.avatar!['d'] as String;
    expect(d.startsWith('data:image/jpeg;base64,'), isTrue);
    final bytes = base64Decode(d.substring(d.indexOf(',') + 1));
    expect(bytes.length, lessThan(40000), reason: 'small, as the web app keeps it');
    await t.runAsync(() async {
      final f = await (await ui.instantiateImageCodec(bytes)).getNextFrame();
      expect((f.image.width, f.image.height), (256, 256));
    });
    expect(find.text('Move and scale'), findsNothing);
    expect(t.widget<AvatarView>(find.byType(AvatarView)).pick.t, 'photo');
    // Remove photo brings the default back
    await tapK(t, 'meAvBtn', 800);
    expect(k('avRemove'), findsOneWidget);
    await tapK(t, 'avRemove', 800);
    expect(s.avatar, isNull);
    expect(t.widget<AvatarView>(find.byType(AvatarView)).pick.t, 'none');
  });

  testWidgets('a file that isn’t a photo says so, and nothing changes', (t) async {
    final s = await openMe(t, lang: 'zh');
    AvatarPics.pick = () async => Uint8List.fromList(utf8.encode('not a picture'));
    await tapK(t, 'meAvBtn', 800);
    expect(find.text('头像'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(k('avPhotos'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await step(t, 400);
    expect(find.text('这张照片打不开。'), findsOneWidget);
    expect(s.avatar, isNull);
    await step(t, 3000);
  });

  test('the joined-stars picture is 星宿 in 轻伴, 星座 in Bluemoon (copy review, 0.264.1)', () {
    addTearDown(() => editionOverride = null);
    expect(findAvatar('stars')!.zh, '星座');
    editionOverride = Edition.china;
    expect(findAvatar('stars')!.zh, '星宿');
    expect(findAvatar('full')!.zh, '满月');
  });
}

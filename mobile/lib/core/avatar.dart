// Which profile picture shows, and how a photo is cropped: a port of the web app's js/avatars.js (choose, fit).
// The choice is saved as the web app saves it (S.avatar): {t:'icon', id} | {t:'google'} | {t:'photo', d: <jpeg data URL>},
// and nothing saved means the default.
import 'dart:math' as math;

/// The size, in pixels, of a cropped photo's square (the web app's SIZE).
const avatarPx = 256;

/// What shows: a photo ([d] is its data URL), the Google account's own photo, one of the sky pictures ([id]), or the plain person.
typedef AvatarPick = ({String t, String? id, String? d});

/// The pictures, thirteen by Alicja (0.329.0; Tengbo, 2026-12-28: "Alicja designed all these icons for the profile, shall
/// we start to put them all in the app already to replace what we have before on both bluemoon & 轻伴"): id, and the
/// finished fasts that open it (0 for open from the start, as every one is; Tengbo, 6 Dec 2026). In the picker's order:
/// the four with a colour of their own, the five on blue, the four on black. Friends' server knows the same ids
/// (supabase/friends_avatars.sql), so a new one goes there first.
const avatarIds = [
  ('redsun', 0), ('sunrise', 0), ('lantern', 0), ('star', 0), //
  ('crescent', 0), ('blue1', 0), ('blue2', 0), ('blue3', 0), ('blue4', 0), //
  ('full', 0), ('moon1', 0), ('moon2', 0), ('moon3', 0),
];

/// The drawn pictures of before 0.329.0 that have no counterpart, and the one each became. They stay in people's saved
/// data and on Friends' server, so they are read for good and never written any more.
const avatarOld = {'stars': 'star', 'tea': 'redsun', 'drop': 'blue4', 'eclipse': 'moon3'};

/// The picture an id stands for now; null for one this app does not know.
String? avatarNowId(String? id) {
  final k = avatarOld[id] ?? id;
  return k != null && avatarIds.any((a) => a.$1 == k) ? k : null;
}

/// The pictures a default comes from, by the places the old ones had, so an account whose picture has a counterpart keeps it.
const avatarDefaults = ['crescent', 'full', 'sunrise', 'star', 'stars', 'lantern', 'tea', 'drop'];

int avatarUnlock(String id) => avatarIds.firstWhere((a) => a.$1 == id, orElse: () => ('', -1)).$2;
bool avatarLocked(String id, int done) {
  final u = avatarUnlock(id);
  return u > 0 && done < u;
}

/// One of the open pictures, from the account id: the same id always gives the same picture.
String avatarDefault(String key) {
  const open = avatarDefaults;
  var h = 0;
  for (final c in key.codeUnits) {
    h = (h * 31 + c) & 0xFFFFFFFF;
  }
  return avatarNowId(open[h % open.length])!;
}

/// The web app's choose(saved, auth, done). [key] is the account's id (or email); null when signed out.
AvatarPick chooseAvatar(Map<String, dynamic>? saved, {String? key, String? photo, int done = 0}) {
  final s = saved ?? const {};
  if (s['t'] == 'photo' && s['d'] is String && (s['d'] as String).isNotEmpty) return (t: 'photo', id: null, d: s['d'] as String);
  final icon = s['t'] == 'icon' ? avatarNowId('${s['id']}') : null;
  if (icon != null && !avatarLocked(icon, done)) return (t: 'icon', id: icon, d: null);
  final g = key != null && (photo ?? '').isNotEmpty;
  if (g) return (t: 'google', id: null, d: null); // a saved Google choice, or the default for a Google account
  if (key != null) return (t: 'icon', id: avatarDefault(key), d: null);
  return (t: 'none', id: null, d: null);
}

/// Where a photo of [w] x [h] sits in the square at [zoom] (1 to 4) with its centre moved by ([ox], [oy]): zoom 1 is the smallest
/// size that still covers the square, and the photo never leaves it (the web app's fit).
({double zoom, double scale, double dw, double dh, double ox, double oy, double x, double y}) avatarFit(double w, double h, double zoom, double ox, double oy) {
  zoom = zoom.clamp(1.0, 4.0);
  final s = math.max(avatarPx / w, avatarPx / h) * zoom, dw = w * s, dh = h * s, mx = (dw - avatarPx) / 2, my = (dh - avatarPx) / 2;
  ox = ox.clamp(-mx, mx);
  oy = oy.clamp(-my, my);
  return (zoom: zoom, scale: s, dw: dw, dh: dh, ox: ox, oy: oy, x: (avatarPx - dw) / 2 + ox, y: (avatarPx - dh) / 2 + oy);
}

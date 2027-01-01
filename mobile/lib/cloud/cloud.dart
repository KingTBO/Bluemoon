// Sign-in and backup, a port of js/cloud.js and the web app's syncNow (js/app.js), straight against Supabase's REST API with
// no SDK. The same project and accounts as the web app, so a person signed in on both sees the same fasts.
// Everything works signed out; an account only backs up and syncs.
//
// How each sign-in comes back to the phone:
// - Email: Supabase emails a link. Tapping it opens Supabase in the browser, which sends the phone to
//   app.bluemoon.fasting://auth?code=... (the app's own link, see AndroidManifest.xml and Info.plist).
// - Google: the same, through Google's page in an in-app browser.
// - Apple (iPhone only): Apple's own sheet gives an identity token, which Supabase swaps for a session.
// - Phone (the China edition, lib/core/edition.dart): Supabase texts a 6-digit code; the code typed in the app is swapped
//   for a session. No link comes back, so nothing can be caught on the way.
// The code in the link is useless without the secret this phone kept (PKCE), so another app that catches the link gets nothing.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:app_links/app_links.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand/brand.g.dart';
import '../core/edition.dart';
import '../native/push.dart';
import '../state/ram.dart';
import '../state/stats.dart';
import '../state/store.dart';
import 'merge.dart';

/// Public by design, like js/config.js: Row Level Security (supabase/schema.sql) protects every row. Never the service_role key.
/// The China edition talks to its own Supabase in mainland China (Alibaba Cloud RDS Supabase), given at build time with
/// `--dart-define=CN_CLOUD_URL=... --dart-define=CN_CLOUD_KEY=...` (its publishable key, public like this one). Until that
/// project exists both are empty and the China edition has no sign-in: everything else works signed out.
class CloudCfg {
  static const _url = 'https://eqvdxzbnumuudkqfkyyb.supabase.co';
  static const _key = 'sb_publishable_yU0hHRP2SZy_bVtlrMGJVg_i_8wB-b2';
  static const _cnUrl = String.fromEnvironment('CN_CLOUD_URL');
  static const _cnKey = String.fromEnvironment('CN_CLOUD_KEY');
  static String get url => isChina ? (cnForTests?.$1 ?? _cnUrl) : _url;
  static String get key => isChina ? (cnForTests?.$2 ?? _cnKey) : _key;

  /// Tests only: a China server, as if given at build time.
  static (String, String)? cnForTests;

  /// Is there a server to sign in to? Always for the global edition; for the China edition once its project exists.
  static bool get ready => url.isNotEmpty && key.isNotEmpty;

  /// Where a sign-in comes back to: the app's own link (app.bluemoon.fasting://auth, in the China edition
  /// app.bluemoon.fasting.cn://auth). Supabase must list it under Authentication, URL Configuration, Redirect URLs.
  static const redirect = '${Brand.appId}://auth';
}

/// A signed-in session (the web app's lightly:auth).
class Auth {
  final String access, refresh, email, uid;
  final int exp; // seconds since 1970
  final String? photo, name;
  /// A phone account's number as Supabase keeps it (8613800138000); empty for Apple, Google and email accounts.
  final String phone;
  const Auth({required this.access, required this.refresh, required this.exp, this.email = '', this.uid = '', this.photo, this.name, this.phone = ''});

  factory Auth.fromJson(Map<String, dynamic> j) => Auth(
    access: j['access'] as String,
    refresh: j['refresh'] as String,
    exp: (j['exp'] as num).toInt(),
    email: j['email'] as String? ?? '',
    uid: j['uid'] as String? ?? '',
    photo: j['photo'] as String?,
    name: j['name'] as String?,
    phone: j['phone'] as String? ?? '',
  );
  Map<String, dynamic> toJson() => {'access': access, 'refresh': refresh, 'exp': exp, 'email': email, 'uid': uid, 'photo': photo, 'name': name, 'phone': phone};

  /// From Supabase's session answer (the web app's toAuth).
  factory Auth.fromSession(Map<String, dynamic> r) {
    final u = (r['user'] as Map?)?.cast<String, dynamic>();
    return Auth(
      access: r['access_token'] as String,
      refresh: r['refresh_token'] as String,
      exp: DateTime.now().millisecondsSinceEpoch ~/ 1000 + ((r['expires_in'] as num?)?.toInt() ?? 3600),
      email: u?['email'] as String? ?? '',
      uid: u?['id'] as String? ?? '',
      photo: photoOf(u),
      name: nameOf(u),
      phone: u?['phone'] as String? ?? '',
    );
  }

  /// A Google account's own photo; an email or Apple account has none.
  static String? photoOf(Map<String, dynamic>? u) {
    final m = (u?['user_metadata'] as Map?) ?? const {};
    final p = (m['avatar_url'] ?? m['picture'] ?? '') as String;
    return p.isEmpty ? null : p;
  }

  /// A Google account's first name (given_name, or the first word of the full name).
  static String? nameOf(Map<String, dynamic>? u) {
    final m = (u?['user_metadata'] as Map?) ?? const {};
    final full = '${m['full_name'] ?? m['name'] ?? ''}'.trim();
    final n = '${m['given_name'] ?? (full.isEmpty ? '' : full.split(RegExp(r'\s+')).first)}';
    return n.isEmpty ? null : (n.length > 24 ? n.substring(0, 24) : n);
  }
}

class CloudError implements Exception {
  final String message;
  final int? status; // null: no answer at all (offline)
  const CloudError(this.message, [this.status]);
  @override
  String toString() => message;
}

/// A bilingual line for a toast.
typedef Say = (String en, String zh);

class Cloud extends ChangeNotifier {
  final Store store;
  Cloud(this.store);

  /// Tests swap these for fakes.
  static http.Client Function() get client => _newClient;
  static set client(http.Client Function() f) {
    _drop();
    _newClient = f;
  }

  static http.Client Function() _newClient = http.Client.new;

  /// One client for every call, so its connection to the server stays open between calls instead of being set up again
  /// each time. That costs a few round trips per call, which is little next to Ireland but a lot to 轻伴's server in
  /// Hangzhou from abroad (Tengbo, 2026-12-06: after the code, Today, Friends and making a group were "非常卡").
  static http.Client? _shared;
  static http.Client get _http => _shared ??= _newClient();
  static void _drop() {
    _shared?.close();
    _shared = null;
  }
  static Future<bool> Function(Uri) openBrowser = (u) => launchUrl(u, mode: LaunchMode.inAppBrowserView);
  static Future<AuthorizationCredentialAppleID> Function(String nonce) appleSheet =
      (nonce) => SignInWithApple.getAppleIDCredential(scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName], nonce: nonce);

  static const _ak = 'lightly:auth', _pk = 'lightly:pkce';
  SharedPreferences? _prefs;
  Auth? auth;
  bool busy = false;
  String err = '';
  int at = 0; // when the last backup worked
  int _retry = 0;
  Timer? _t;
  StreamSubscription<Uri>? _links;
  /// Any other link that opened the app (a friend's invite link): Friends takes it (lib/state/friends.dart, takeLink).
  void Function(Uri u)? onLink;

  /// A toast the screens show (Home listens).
  final say = ValueNotifier<Say?>(null);
  void _say(String en, String zh) => say.value = (en, zh);

  bool get signedIn => auth != null;

  // 轻伴 opened only signed in from 0.159.0 (Tengbo, 2026-12-06). Since 0.271.0 it opens like Bluemoon, without an account
  // (Tengbo, 2026-12-15, picked "先用后登"): China's rules on necessary personal information (2021, art. 4: a fitness or
  // utility app's basic function needs none) and App Review 5.1.1(v) both ask that the timer work without a sign-in. The
  // phone number is asked only for Friends and the backup (docs/china-edition.md).

  Future<void> load(SharedPreferences prefs) async {
    _prefs = prefs;
    try {
      final raw = prefs.getString(_ak);
      auth = raw == null ? null : Auth.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      auth = null;
    }
  }

  void _setAuth(Auth? a) {
    auth = a;
    if (a == null) {
      _prefs?.remove(_ak);
    } else {
      _prefs?.setString(_ak, jsonEncode(a.toJson()));
      Stats.agreed(); // 轻伴: signing in needs the agreement ticked, so anonymous counting may start
    }
    notifyListeners();
  }

  /// Called once when the app opens: listens for sign-in links and backs up if signed in.
  void boot() {
    _links ??= AppLinks().uriLinkStream.listen((u) async {
      if (!await handleLink(u)) onLink?.call(u);
    }, onError: (_) {});
    if (signedIn) sync(silent: true);
  }

  /// Back from the background: catch up with changes made on another phone.
  void resumed() {
    if (signedIn && !busy && DateTime.now().millisecondsSinceEpoch - at > 60000) sync(silent: true);
  }

  // ---------- the REST calls (the web app's call()) ----------
  Future<dynamic> call(String path, {String method = 'GET', String? token, Object? body, Map<String, String>? headers}) async {
    final h = {'apikey': CloudCfg.key, 'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token', ...?headers};
    http.Response r;
    try {
      final req = http.Request(method, Uri.parse('${CloudCfg.url}$path'))..headers.addAll(h);
      if (body != null) req.body = jsonEncode(body);
      r = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 20)));
    } catch (e) {
      _drop(); // a broken or stuck connection: the next call starts a fresh one
      throw const CloudError('offline');
    }
    dynamic j;
    try {
      j = r.body.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {}
    if (r.statusCode < 200 || r.statusCode > 299) {
      final m = j is Map ? (j['msg'] ?? j['error_description'] ?? j['message'] ?? j['error']) : null;
      throw CloudError('${m ?? 'HTTP ${r.statusCode}'}', r.statusCode);
    }
    return j;
  }

  // ---------- PKCE: a secret kept on this phone, and its hash sent with the sign-in ----------
  static String _random(int bytes) {
    final r = math.Random.secure();
    return base64UrlEncode([for (var i = 0; i < bytes; i++) r.nextInt(256)]).replaceAll('=', '');
  }

  static String challenge(String verifier) => base64UrlEncode(sha256.convert(utf8.encode(verifier)).bytes).replaceAll('=', '');

  String _newVerifier() {
    final v = _random(48);
    _prefs?.setString(_pk, v);
    return v;
  }

  /// Is this sign-in switched on in Supabase? (the web app's providerOn; Google, Apple)
  Future<bool> providerOn(String name) async {
    try {
      final st = await call('/auth/v1/settings');
      return st is Map && st['external'] is Map && st['external'][name] == true;
    } catch (_) {
      return false;
    }
  }

  // ---------- Email: a sign-in link ----------
  Future<void> sendLink(String email) async {
    final v = _newVerifier();
    await call(
      '/auth/v1/otp?redirect_to=${Uri.encodeComponent(CloudCfg.redirect)}',
      method: 'POST',
      body: {'email': email, 'create_user': true, 'code_challenge': challenge(v), 'code_challenge_method': 's256'},
    );
  }

  // ---------- Google: Google's page in an in-app browser, then back through the link ----------
  // Google is always asked for its list of accounts (prompt=select_account, which Supabase hands on to Google). Without
  // it Google signs in with whichever account the phone's browser used last and never asks, so someone who picked the
  // wrong account once could not get to the right one (Tengbo's friend, 2026-12-03).
  Uri oauthUrl(String provider, String verifier) => Uri.parse(
    '${CloudCfg.url}/auth/v1/authorize?provider=$provider&redirect_to=${Uri.encodeComponent(CloudCfg.redirect)}'
    '&code_challenge=${challenge(verifier)}&code_challenge_method=s256${provider == 'google' ? '&prompt=select_account' : ''}',
  );

  /// Opens the provider's page. Returns false when it couldn't (switched off in Supabase, or no browser).
  Future<bool> oauth(String provider) async {
    if (!await providerOn(provider)) return false;
    return openBrowser(oauthUrl(provider, _newVerifier()));
  }

  // ---------- Apple: the system sheet, then Supabase swaps Apple's token for a session ----------
  /// Returns null when the person closed Apple's sheet.
  Future<Auth?> apple() async {
    final raw = _random(24);
    final AuthorizationCredentialAppleID cred;
    try {
      cred = await appleSheet(sha256.convert(utf8.encode(raw)).toString());
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      throw CloudError(e.message);
    }
    final tok = cred.identityToken;
    if (tok == null) throw const CloudError('Apple sent no token');
    final r = await call('/auth/v1/token?grant_type=id_token', method: 'POST', body: {'provider': 'apple', 'id_token': tok, 'nonce': raw});
    final a = Auth.fromSession((r as Map).cast());
    // Apple shares the name only the first time, and only here: keep it as the name on Me if there is none yet
    final given = (cred.givenName ?? '').trim();
    _setAuth(given.isEmpty || (a.name ?? '').isNotEmpty ? a : Auth.fromJson({...a.toJson(), 'name': given}));
    await sync(silent: true);
    return a;
  }

  // ---------- Phone (China edition): a 6-digit code by text, typed back into the app ----------
  // Supabase makes the code and hands it to Alibaba Cloud's texts (its Aliyun SMS provider, or the Send SMS hook), so the
  // app never sees or keeps it. Numbers are +86 only (cnPhone in lib/core/edition.dart).
  /// Asks for a code. [phone] is +86 and 11 digits. Supabase lets the same number ask again only after a wait (60 s by
  /// default): that comes back as a CloudError with status 429, which [phoneSay] words.
  Future<void> sendPhoneCode(String phone) async {
    await call('/auth/v1/otp', method: 'POST', body: {'phone': phone, 'create_user': true, 'channel': 'sms'});
  }

  /// Swaps the typed code for a session. A wrong or expired code is a CloudError (403), worded by [phoneSay].
  Future<Auth> verifyPhoneCode(String phone, String code) async {
    final r = await call('/auth/v1/verify', method: 'POST', body: {'type': 'sms', 'phone': phone, 'token': code});
    final a = Auth.fromSession((r as Map).cast());
    _setAuth(a);
    Stats.log('sign_in', d: 'phone');
    _say('Signed in.', '已登录。');
    await sync(silent: true);
    return a;
  }

  /// 本机号码一键登录 (lib/cn/one_tap.dart): the carrier's one-time [token] goes to the China server, which asks Alibaba
  /// for the number (GetMobile) and signs it in through the same phone accounts as a texted code.
  Future<Auth> oneTapSignIn(String token) async {
    final r = await call('/functions/v1/one-tap', method: 'POST', body: {'token': token});
    final a = Auth.fromSession((r as Map).cast());
    _setAuth(a);
    Stats.log('sign_in', d: 'onetap');
    _say('Signed in.', '已登录。');
    await sync(silent: true);
    return a;
  }

  /// What to say when asking for or checking a code went wrong.
  static Say phoneSay(CloudError e) {
    if (e.message == 'offline') return ('No connection. Try again in a moment.', '没有网络，请稍后再试。');
    // 轻伴's own server keeps the one-text-a-minute rule in its text helper (0.183.0, so one-tap is never held back
    // by it), and Supabase Auth passes the helper's "not yet" on as a 500 with these words
    if (e.status == 429 || e.message.contains('Invalid payload sent to hook')) {
      return ('Wait a minute before asking for another code.', '请稍等一分钟再获取验证码。');
    }
    if (e.status == 403 || e.status == 401 || e.message.contains('expired')) {
      return ('That code is wrong or has expired. Check it, or ask for a new one.', '验证码不对或已过期，请检查或重新获取。');
    }
    return ('Couldn’t send the code. Try again in a moment.', '验证码没有发出，请稍后再试。');
  }

  // ---------- the way back: app.bluemoon.fasting://auth?code=... ----------
  /// Returns true when the link was a sign-in link (whether or not it worked).
  Future<bool> handleLink(Uri u) async {
    if ('${u.scheme}://${u.host}' != CloudCfg.redirect) return false;
    if (defaultTargetPlatform == TargetPlatform.iOS) unawaited(closeInAppWebView().catchError((_) {}));
    final p = {...u.queryParameters};
    if (u.fragment.contains('=')) p.addAll(Uri.splitQueryString(u.fragment));
    try {
      if (p['error'] != null || p['error_code'] != null) {
        final code = p['error_code'] ?? p['error'];
        throw CloudError(code == 'otp_expired' ? 'expired' : (p['error_description'] ?? code ?? 'error'));
      }
      Map<String, dynamic> session;
      if (p['code'] != null) {
        final v = _prefs?.getString(_pk);
        if (v == null) throw const CloudError('other phone');
        session = ((await call('/auth/v1/token?grant_type=pkce', method: 'POST', body: {'auth_code': p['code'], 'code_verifier': v})) as Map).cast();
        _prefs?.remove(_pk);
      } else if (p['access_token'] != null) {
        final user = await call('/auth/v1/user', token: p['access_token']);
        session = {'access_token': p['access_token'], 'refresh_token': p['refresh_token'], 'expires_in': int.tryParse(p['expires_in'] ?? ''), 'user': user};
      } else {
        return true;
      }
      _setAuth(Auth.fromSession(session));
      _say('Signed in.', '已登录。');
      await sync(silent: true);
    } on CloudError catch (e) {
      _say(
        e.message == 'expired'
            ? 'That sign-in link has expired or was used already. Send a new one.'
            : e.message == 'other phone'
                ? 'Open the sign-in link on the phone that asked for it.'
                : 'Couldn’t sign in: ${e.message}',
        e.message == 'expired' ? '登录链接已过期或已使用，请重新发送。' : e.message == 'other phone' ? '请在发出请求的那台手机上打开登录链接。' : '没能登录：${e.message}',
      );
    }
    return true;
  }

  // ---------- the session ----------
  Future<String> token() async {
    final a = auth;
    if (a == null) throw const CloudError('signed out', 401);
    if (a.exp - 60 > DateTime.now().millisecondsSinceEpoch ~/ 1000) return a.access;
    try {
      final r = ((await call('/auth/v1/token?grant_type=refresh_token', method: 'POST', body: {'refresh_token': a.refresh})) as Map).cast<String, dynamic>();
      final n = Auth.fromSession(r);
      _setAuth(
        Auth(
          access: n.access,
          refresh: n.refresh,
          exp: n.exp,
          email: n.email.isEmpty ? a.email : n.email,
          uid: n.uid.isEmpty ? a.uid : n.uid,
          photo: r['user'] == null ? a.photo : n.photo,
          name: r['user'] == null ? a.name : n.name,
        ),
      );
      return n.access;
    } on CloudError catch (e) {
      if (e.status == 400 || e.status == 401) _setAuth(null);
      rethrow;
    }
  }

  /// Is this sign-in still good? 401, 403 or 404 means the account is gone (deleted on another phone); anything else
  /// (offline, a server hiccup) says nothing, so the phone stays signed in.
  Future<bool> alive() async {
    if (auth == null) return false;
    try {
      await call('/auth/v1/user', token: await token());
      return true;
    } on CloudError catch (e) {
      if (e.status == 401 || e.status == 403 || e.status == 404) {
        _setAuth(null);
        return false;
      }
      return auth != null;
    }
  }

  void signOut() {
    final a = auth;
    _t?.cancel();
    _setAuth(null);
    at = 0;
    err = '';
    store.name = null;
    store.save();
    if (a != null) {
      // first this phone stops getting that account's cheers (lib/native/push.dart), then the session ends on the server
      Push.i
          .signingOut((t) => call('/rest/v1/rpc/drop_push_token', method: 'POST', token: a.access, body: {'p_token': t}))
          .whenComplete(() => call('/auth/v1/logout', method: 'POST', token: a.access).catchError((_) => null));
    }
  }

  /// The server checks the person's own token and deletes the account, the backup and the profile picture
  /// (supabase/functions/delete-account). Only after it says ok is the session dropped here.
  /// Send feedback (0.182.0): one message from Me's form (lib/core/feedback.dart has its shape). Bluemoon's goes to the
  /// Supabase function `feedback`, which keeps it in the `feedback` table and posts it to the team's Slack; 轻伴's to the
  /// China server's helper, which keeps it in China. Works signed out: no token, no account, nothing that names the person.
  Future<void> sendFeedback(Map<String, String> body) async {
    await call('/functions/v1/feedback', method: 'POST', body: body);
  }

  /// Apple asks apps that offer Sign in with Apple to revoke Apple's tokens when an account is deleted (App Review
  /// 5.1.1(v)). The server knows whether the account is an Apple one: if it is, and Apple's key is set on the server, the
  /// first call deletes nothing and answers `apple: true`. Apple's own sheet then gives a fresh authorization code
  /// ([appleCode]), and the second call sends it with the request: the server swaps it for Apple's token, revokes that,
  /// then deletes. Closing Apple's sheet stops the deletion ([deleteCanceled]). Only on iPhone, where Apple sign-in lives.
  static Future<String?> Function() appleCode = () async {
    try {
      return (await SignInWithApple.getAppleIDCredential(scopes: const [])).authorizationCode;
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      throw CloudError(e.message);
    }
  };
  static const deleteCanceled = 'canceled';

  Future<void> deleteAccount() async {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    var r = await call('/functions/v1/delete-account', method: 'POST', token: await token(), body: {if (ios) 'ios': true});
    if (ios && r is Map && r['apple'] == true && r['ok'] != true) {
      final code = await appleCode();
      if (code == null) throw const CloudError(deleteCanceled);
      r = await call('/functions/v1/delete-account', method: 'POST', token: await token(), body: {'ios': true, 'apple_code': code});
    }
    if (r is! Map || r['ok'] != true) throw const CloudError('not deleted');
    _t?.cancel();
    _setAuth(null);
    at = 0;
    err = '';
    store.cloudUid = null;
    store.name = null;
    if (store.avatar?['t'] == 'google') store.avatar = null; // that photo belonged to the account
    store.save();
  }

  // ---------- backup ----------
  Future<Map<String, dynamic>?> pull() async {
    final rows = await call('/rest/v1/lightly_state?select=data,updated_at', token: await token());
    return rows is List && rows.isNotEmpty ? (rows.first as Map).cast<String, dynamic>() : null;
  }

  Future<void> push(Map<String, dynamic> data) async {
    final t = await token();
    await call(
      '/rest/v1/lightly_state?on_conflict=user_id',
      method: 'POST',
      token: t,
      headers: {'Prefer': 'resolution=merge-duplicates,return=minimal'},
      body: {'user_id': auth!.uid, 'data': scrub(data), 'updated_at': DateTime.now().toUtc().toIso8601String()},
    );
  }

  Future<dynamic> rpc(String name, [Map<String, dynamic>? args]) async => call('/rest/v1/rpc/$name', method: 'POST', token: await token(), body: args ?? {});

  /// Erase everything while signed in: the backup is part of "everything", so an empty, newest copy replaces it (the account stays).
  Future<void> eraseBackup(Map<String, dynamic> blank) async {
    _t?.cancel();
    try {
      await rpc('trend_leave');
    } on CloudError catch (e) {
      if (e.status != 404) rethrow;
    }
    await push(blank);
  }

  /// A change was saved: back it up a few seconds later (several quick changes go up together).
  void soon() {
    if (!signedIn) return;
    _t?.cancel();
    _t = Timer(const Duration(seconds: 4), () => sync(silent: true));
  }

  /// Pull the backup, merge it with this phone, put the result back (the web app's syncNow).
  Future<void> sync({bool silent = false}) async {
    final a = auth;
    if (a == null || busy) return;
    busy = true;
    err = '';
    notifyListeners();
    try {
      final row = await pull();
      final remote = row?['data'];
      if (remote is Map) {
        final local = store.cloudJson(); // the Ramadan preview stays on this phone
        if (store.cloudUid != a.uid) local['mod'] = 0; // first time on this phone: the account's settings win, fasts are combined
        final m = merge(local, remote.cast<String, dynamic>())..['cloudUid'] = a.uid;
        final p = m['place'];
        if (p is Map && p['key'] == 'here' && p['lat'] == null) m['place'] = {'key': 'zone'}; // coordinates stay on the phone
        store.applyCloud(m);
        if (store.onboarded) store.careApply();
        store.save(quiet: true);
        store.refresh();
      } else {
        store.cloudUid = a.uid;
        store.save(quiet: true);
      }
      await push(store.cloudJson());
      at = DateTime.now().millisecondsSinceEpoch;
      _retry = 0;
      if (!silent) _say('Backed up.', '已备份。');
    } on CloudError catch (e) {
      err = e.message;
      _retry++;
      if (_retry <= 3) {
        _t?.cancel();
        _t = Timer(Duration(minutes: _retry), () => sync(silent: true));
      }
      if (!silent) _say('Couldn’t back up: ${e.message}', '备份失败：${e.message}');
      // the account may be gone (deleted on another phone), or the sign-in expired: sign out here and say why
      if (auth == null) {
        _gone(false);
      } else if (!await alive()) {
        _gone(true);
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  void _gone(bool deleted) {
    _t?.cancel();
    err = '';
    at = 0;
    store.cloudUid = null;
    store.name = null;
    if (store.avatar?['t'] == 'google') store.avatar = null;
    store.save(quiet: true);
    store.refresh();
    _say(
      deleted ? 'This account no longer exists, so you’re signed out. Your fasts are still on this phone.' : 'Your sign-in expired, so you’re signed out. Your fasts are still on this phone.',
      deleted ? '这个账号已不存在，已退出登录。断食记录仍在这台手机上。' : '登录已过期，已退出登录。断食记录仍在这台手机上。',
    );
  }

  @override
  void dispose() {
    _t?.cancel();
    _links?.cancel();
    say.dispose();
    super.dispose();
  }
}

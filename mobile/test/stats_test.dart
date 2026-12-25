// 轻伴's anonymous usage numbers (lib/state/stats.dart): nothing before the agreement, only known events, only the
// allowed fields, batches of 50, and what the server refused for good doesn't come back.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/state/stats.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<Map<String, dynamic>> sent;
  late int status;

  setUp(() async {
    sent = [];
    status = 200;
    SharedPreferences.setMockInitialValues({});
    Stats.reset();
    Stats.onForTests = true;
    Cloud.client = () => MockClient((r) async {
          sent.add({'path': r.url.path, ...jsonDecode(r.body) as Map<String, dynamic>});
          return http.Response('{}', status);
        });
    await Stats.load(await SharedPreferences.getInstance());
  });

  tearDown(() {
    Stats.reset();
    Stats.onForTests = null;
    Cloud.client = http.Client.new;
  });

  test('nothing is counted before the agreement', () async {
    Stats.log('setup_done', plan: '16');
    await Stats.flush();
    expect(Stats.waiting, isEmpty);
    expect(sent, isEmpty);
  });

  test('not in the edition: agreeing does nothing', () async {
    Stats.onForTests = false;
    Stats.agreed();
    Stats.log('app_open');
    expect(Stats.on, isFalse);
    expect(Stats.waiting, isEmpty);
  });

  test('after the agreement: known events only, with only plan and one word', () async {
    Stats.agreed();
    Stats.log('fast_end', plan: '16', d: 'goal');
    Stats.log('weight', d: '72'); // not on the list
    expect(Stats.waiting.length, 1);
    await Stats.flush();
    expect(sent.single['path'], '/functions/v1/events');
    expect(sent.single['install'], matches(RegExp(r'^[0-9a-f]{32}$')));
    final e = (sent.single['events'] as List).single as Map;
    expect(e.keys.toSet(), {'e', 'at', 'plan', 'd'});
    expect(e['e'], 'fast_end');
    expect(Stats.waiting, isEmpty);
  });

  test('the same random id every time, kept on the phone', () async {
    Stats.agreed();
    Stats.log('cheer_send');
    await Stats.flush();
    Stats.log('cheer_send');
    await Stats.flush();
    expect(sent[0]['install'], sent[1]['install']);
  });

  test('server down: events wait; refused for good: they go', () async {
    Stats.agreed();
    status = 503;
    Stats.log('group_make');
    await Stats.flush();
    expect(Stats.waiting.length, 1);
    // kept across a restart
    await Stats.load(await SharedPreferences.getInstance());
    expect(Stats.waiting.length, 1);
    status = 400;
    await Stats.flush();
    expect(Stats.waiting, isEmpty);
  });

  test('batches of 50, and at most 200 wait', () async {
    Stats.agreed();
    status = 503;
    for (var i = 0; i < 230; i++) {
      Stats.log('app_open');
    }
    expect(Stats.waiting.length, 200);
    status = 200;
    await Stats.flush();
    await Future<void>.delayed(Duration.zero);
    for (var i = 0; i < 10 && Stats.waiting.isNotEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(Stats.waiting, isEmpty);
    expect(sent.where((s) => (s['events'] as List).length == 50).length, greaterThanOrEqualTo(4));
  });

  test('daily events once a day; app opens once per 30 minutes', () async {
    Stats.agreed();
    Stats.daily('live_on');
    Stats.daily('live_on');
    Stats.opened();
    Stats.opened();
    await Stats.flush();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await Stats.flush();
    final names = [
      for (final s in sent) ...(s['events'] as List).map((e) => (e as Map)['e']),
      ...Stats.waiting.map((e) => e['e']),
    ];
    expect(names.where((n) => n == 'live_on').length, 1);
    expect(names.where((n) => n == 'app_open').length, 1);
  });

  test('crash reports: cut short, at most 5 a day', () async {
    Stats.agreed();
    for (var i = 0; i < 7; i++) {
      await Stats.crash(StateError('x' * 3000), StackTrace.current);
    }
    final c = sent.where((s) => s['path'] == '/functions/v1/crash').toList();
    expect(c.length, 5);
    expect((c.first['message'] as String).length, 1000);
  });
}

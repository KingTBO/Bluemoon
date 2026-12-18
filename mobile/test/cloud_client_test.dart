// The REST calls share one HTTP client, so its connection stays open between calls (lib/cloud/cloud.dart). Opening a
// new one per call cost several round trips each, which made 轻伴 slow against its server in Hangzhou from abroad
// (Tengbo, 2026-12-06). A failed call drops the client, so a stuck connection is not reused.
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => Cloud.client = http.Client.new);

  test('calls share one client; a failure starts a fresh one', () async {
    SharedPreferences.setMockInitialValues({});
    var made = 0, closed = 0, fail = false;
    Cloud.client = () {
      made++;
      return _Counting(MockClient((r) async {
        if (fail) throw http.ClientException('connection reset');
        return http.Response('[]', 200);
      }), () => closed++);
    };
    final c = Cloud(Store());
    await c.call('/rest/v1/a');
    await c.call('/rest/v1/b');
    await Future.wait([c.call('/rest/v1/c'), c.call('/rest/v1/d')]);
    expect(made, 1);
    expect(closed, 0);

    fail = true;
    await expectLater(c.call('/rest/v1/e'), throwsA(isA<CloudError>()));
    expect(closed, 1);
    fail = false;
    await c.call('/rest/v1/f');
    expect(made, 2);

    // swapping the factory (as tests do) drops the old client too
    Cloud.client = http.Client.new;
    expect(closed, 2);
  });
}

class _Counting extends http.BaseClient {
  final http.Client inner;
  final void Function() onClose;
  _Counting(this.inner, this.onClose);
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => inner.send(request);
  @override
  void close() => onClose();
}

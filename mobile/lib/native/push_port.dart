// What Push (push.dart) needs from the phone. Bluemoon: FirebasePort (push_fcm.dart). 轻伴: ApnsPort (push_apns.dart).
// Tests use a fake.
abstract class PushPort {
  Future<void> init();
  Future<String> permission();
  Future<String> ask();
  Future<String?> token();
  Stream<String> get onToken;
  Stream<Map<String, dynamic>> get onMessage;
  Stream<Map<String, dynamic>> get onOpen;
  Future<Map<String, dynamic>?> initial();
}

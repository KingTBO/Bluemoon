// 轻伴's build: copied over push_impl.dart by tool/apply_brand.dart --edition cn. Apple's push service only, no Firebase.
import 'push_apns.dart';
import 'push_port.dart';

PushPort makePushPort() => ApnsPort();

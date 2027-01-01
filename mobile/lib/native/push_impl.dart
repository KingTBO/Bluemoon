// Which push service this build uses (push.dart). The China build replaces this file with push_impl_cn.dart
// (tool/apply_brand.dart, brand.json "noFirebase"), so Firebase isn't in 轻伴 at all.
import '../core/edition.dart';
import 'push_apns.dart';
import 'push_fcm.dart';
import 'push_port.dart';

PushPort makePushPort() => isChina ? ApnsPort() : FirebasePort();

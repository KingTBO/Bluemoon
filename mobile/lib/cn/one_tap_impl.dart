// Every build except 轻伴's own: no one-tap SDK (see one_tap.dart). The China build replaces this file with
// one_tap_ali.dart on the build machine.
import 'one_tap.dart';

OneTap makeOneTap() => const OneTapNone();

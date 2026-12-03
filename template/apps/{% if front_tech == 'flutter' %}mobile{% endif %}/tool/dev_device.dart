// The device of `make dev`: reads `flutter devices --machine` on stdin and
// prints `<id> <targetPlatform>` of the device given as argument, otherwise of
// the first Android or iOS one; prints nothing when there is none.
//
//   flutter devices --machine | dart tool/dev_device.dart [<device id>]
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final input = await stdin.transform(utf8.decoder).join();
  final chosen = chooseDevice(input, args.isEmpty ? null : args.first);
  if (chosen != null) stdout.writeln('${chosen.id} ${chosen.platform}');
}

({String id, String platform})? chooseDevice(String json, String? wanted) {
  final Object? decoded;
  try {
    decoded = jsonDecode(json);
  } on FormatException {
    return null;
  }
  if (decoded is! List<Object?>) return null;
  for (final device in decoded.whereType<Map<String, Object?>>()) {
    final id = device['id'];
    final platform = device['targetPlatform'];
    if (id is! String || platform is! String) continue;
    final mobile = platform.startsWith('android') || platform.startsWith('ios');
    if (wanted != null ? id == wanted && mobile : mobile) {
      return (id: id, platform: platform);
    }
  }
  return null;
}

// Checks the configuration of a build profile before the build (EXP-2,
// MASVS-NETWORK-1): the values the app validates at start-up, refused here
// already. Only the name of a wrong variable is printed, never its value.
//
//   dart run tool/check_config.dart config/<profile>.json [NAME=value ...]
import 'dart:convert';
import 'dart:io';

import 'package:app/core/config/app_config.dart';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln(
      'usage: dart run tool/check_config.dart config/<profile>.json [NAME=value ...]',
    );
    exitCode = 2;
    return;
  }
  final values = (jsonDecode(
    File(args.first).readAsStringSync(),
  ) as Map<String, Object?>).map((key, value) => MapEntry(key, '$value'));
  for (final pair in args.skip(1)) {
    final index = pair.indexOf('=');
    if (index > 0 && index < pair.length - 1) {
      values[pair.substring(0, index)] = pair.substring(index + 1);
    }
  }
  try {
    final config = AppConfig.parse(values);
    stdout.writeln(
      'check-config: ${args.first}, profile ${config.profile.name}, valid',
    );
  } on ConfigError catch (error) {
    stderr.writeln(
      'check-config: ${args.first}: ${error.variable} ${error.reason}',
    );
    exitCode = 1;
  }
}

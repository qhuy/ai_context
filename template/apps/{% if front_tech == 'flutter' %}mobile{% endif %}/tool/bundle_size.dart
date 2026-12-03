// Size and fingerprint of the Android package (PRF-4, MNT-2), without any
// dependency: the entries are read from the central directory of the APK.
//
//   dart run tool/bundle_size.dart <apk>                 size against tool/bundle-reference.json (+20 % at most)
//   dart run tool/bundle_size.dart <apk> --record        records the size as the reference
//   dart run tool/bundle_size.dart <apk> --fingerprint   prints the fingerprint of the content
//
// The fingerprint covers every entry (name, CRC-32, size) but the signature
// (META-INF/): two builds of the same sources must have the same one.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const referencePath = 'tool/bundle-reference.json';
const allowedGrowth = 0.20;

void main(List<String> args) {
  final paths = args.where((a) => !a.startsWith('--')).toList();
  if (paths.length != 1) {
    stderr.writeln(
      'usage: dart run tool/bundle_size.dart <apk> [--record|--fingerprint]',
    );
    exitCode = 2;
    return;
  }
  final apk = File(paths.single);
  if (!apk.existsSync()) {
    stderr.writeln('bundle-size: ${apk.path} not found; run make build');
    exitCode = 1;
    return;
  }
  if (args.contains('--fingerprint')) {
    stdout.writeln(fingerprint(apk));
    return;
  }
  final size = apk.lengthSync();
  final reference = File(referencePath);
  if (args.contains('--record')) {
    reference.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert({'apk-arm64-release': size})}\n',
    );
    stdout.writeln('bundle-size: reference recorded, $size bytes');
    return;
  }
  final recorded = (jsonDecode(
    reference.readAsStringSync(),
  ) as Map<String, Object?>)['apk-arm64-release'];
  if (recorded is! int || recorded <= 0) {
    stderr.writeln(
      'bundle-size: no reference in $referencePath; run make bundle-reference',
    );
    exitCode = 1;
    return;
  }
  final growth = (size - recorded) / recorded;
  final percent = (growth * 100).toStringAsFixed(1);
  if (growth > allowedGrowth) {
    stderr.writeln(
      'bundle-size: $size bytes, $percent % over the reference ($recorded): exceeds +20 %',
    );
    exitCode = 1;
    return;
  }
  stdout.writeln(
    'bundle-size: $size bytes, $percent % against the reference ($recorded), within +20 %',
  );
}

/// Name, CRC-32 and size of every entry but META-INF/, folded by FNV-1a.
String fingerprint(File apk) {
  final entries =
      readEntries(apk.readAsBytesSync())
          .where((e) => !e.name.startsWith('META-INF/'))
          .map((e) => '${e.name}\t${e.crc}\t${e.size}')
          .toList()
        ..sort();
  var hash = 0xcbf29ce484222325;
  const prime = 0x100000001b3;
  for (final byte in utf8.encode(entries.join('\n'))) {
    hash = (hash ^ byte) * prime;
  }
  return '${entries.length} entries, fingerprint ${hash.toUnsigned(64).toRadixString(16).padLeft(16, '0')}';
}

/// Entries of the central directory of a zip file.
List<({String name, int crc, int size})> readEntries(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  var end = bytes.length - 22;
  while (end >= 0 && data.getUint32(end, Endian.little) != 0x06054b50) {
    end -= 1;
  }
  if (end < 0) throw const FormatException('not a zip file');
  final count = data.getUint16(end + 10, Endian.little);
  var offset = data.getUint32(end + 16, Endian.little);
  final entries = <({String name, int crc, int size})>[];
  for (var i = 0; i < count; i++) {
    if (data.getUint32(offset, Endian.little) != 0x02014b50) {
      throw const FormatException('broken central directory');
    }
    final crc = data.getUint32(offset + 16, Endian.little);
    final size = data.getUint32(offset + 24, Endian.little);
    final nameLength = data.getUint16(offset + 28, Endian.little);
    final extra = data.getUint16(offset + 30, Endian.little);
    final comment = data.getUint16(offset + 32, Endian.little);
    final name = utf8.decode(
      bytes.sublist(offset + 46, offset + 46 + nameLength),
    );
    entries.add((name: name, crc: crc, size: size));
    offset += 46 + nameLength + extra + comment;
  }
  return entries;
}

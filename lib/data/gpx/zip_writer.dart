import 'dart:convert';
import 'dart:io' show ZLibEncoder;
import 'dart:typed_data';

import 'zip_reader.dart' show maxZipEntries;

/// One file for [writeZip]: a name and its bytes.
typedef ZipFile = ({String name, List<int> bytes});

/// Builds a ZIP archive of [files] (#169): deflate, or stored when that is
/// smaller, UTF-8 names, and a name that is already taken gets ` (2)`, ` (3)`
/// before its extension. At most [maxZipEntries] files.
Uint8List writeZip(List<ZipFile> files) {
  if (files.length > maxZipEntries) {
    throw ArgumentError.value(files.length, 'files', 'too many files');
  }
  final body = BytesBuilder(copy: false);
  final directory = BytesBuilder(copy: false);
  final used = <String>{};
  for (final file in files) {
    final name = utf8.encode(_unique(file.name, used));
    final raw = Uint8List.fromList(file.bytes);
    final packed = Uint8List.fromList(
      ZLibEncoder(raw: true, level: 6).convert(raw),
    );
    final deflated = packed.length < raw.length;
    final data = deflated ? packed : raw;
    final crc = _crc32(raw);
    final offset = body.length;

    body
      ..add(_header(0x04034b50, [20, 0x0800, deflated ? 8 : 0, 0, 0x21]))
      ..add(_u32(crc))
      ..add(_u32(data.length))
      ..add(_u32(raw.length))
      ..add(_u16(name.length))
      ..add(_u16(0))
      ..add(name)
      ..add(data);

    directory
      ..add(_header(0x02014b50, [20, 20, 0x0800, deflated ? 8 : 0, 0, 0x21]))
      ..add(_u32(crc))
      ..add(_u32(data.length))
      ..add(_u32(raw.length))
      ..add(_u16(name.length))
      ..add(_u16(0)) // extra
      ..add(_u16(0)) // comment
      ..add(_u16(0)) // disk
      ..add(_u16(0)) // internal attributes
      ..add(_u32(0)) // external attributes
      ..add(_u32(offset))
      ..add(name);
  }
  final directoryStart = body.length;
  final directoryBytes = directory.takeBytes();
  body
    ..add(directoryBytes)
    ..add(_u32(0x06054b50))
    ..add(_u16(0))
    ..add(_u16(0))
    ..add(_u16(files.length))
    ..add(_u16(files.length))
    ..add(_u32(directoryBytes.length))
    ..add(_u32(directoryStart))
    ..add(_u16(0));
  return body.takeBytes();
}

/// A signature followed by 16-bit [fields], in file order.
Uint8List _header(int signature, List<int> fields) {
  final out = BytesBuilder(copy: false)..add(_u32(signature));
  for (final field in fields) {
    out.add(_u16(field));
  }
  return out.takeBytes();
}

String _unique(String name, Set<String> used) {
  var candidate = name;
  var n = 2;
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final extension = dot > 0 ? name.substring(dot) : '';
  while (!used.add(candidate)) {
    candidate = '$stem ($n)$extension';
    n++;
  }
  return candidate;
}

Uint8List _u16(int value) =>
    (ByteData(2)..setUint16(0, value, Endian.little)).buffer.asUint8List();

Uint8List _u32(int value) =>
    (ByteData(4)..setUint32(0, value, Endian.little)).buffer.asUint8List();

final List<int> _crcTable = List.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = c & 1 != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var crc = 0xffffffff;
  for (final byte in bytes) {
    crc = _crcTable[(crc ^ byte) & 0xff] ^ (crc >> 8);
  }
  return crc ^ 0xffffffff;
}

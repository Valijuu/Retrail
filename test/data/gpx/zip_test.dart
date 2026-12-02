import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/gpx/gpx_reader.dart';
import 'package:retrail/data/gpx/zip_reader.dart';
import 'package:retrail/data/gpx/zip_writer.dart';

String _gpx(String name, {int points = 20}) {
  final pts = [
    for (var i = 0; i < points; i++)
      '<trkpt lat="${(48 + i * 1e-4).toStringAsFixed(6)}" lon="11.000000"/>',
  ].join();
  return '<?xml version="1.0"?><gpx version="1.1"><trk><name>$name</name>'
      '<trkseg>$pts</trkseg></trk></gpx>';
}

ZipFile _file(String name, String text) =>
    (name: name, bytes: utf8.encode(text));

Uint8List _zip(Map<String, String> files) =>
    writeZip([for (final e in files.entries) _file(e.key, e.value)]);

List<String> _titles(List<GpxRead> reads) => [
  for (final r in reads)
    switch (r) {
      GpxRoute(:final route) => route.title,
      GpxRejected(:final failure) => 'x:${failure.name}',
    },
];

/// A one-entry archive written by hand, so its declared sizes can lie.
Uint8List _handmade({
  required List<int> packed,
  required int method,
  int flags = 0,
  int declaredSize = 1,
  String name = 'a.gpx',
}) {
  final n = utf8.encode(name);
  final out = BytesBuilder();
  void u16(int v) => out.add([v & 0xff, v >> 8]);
  void u32(int v) =>
      out.add([v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, v >> 24]);
  u32(0x04034b50);
  u16(20);
  u16(flags);
  u16(method);
  u16(0);
  u16(0x21);
  u32(0);
  u32(packed.length);
  u32(declaredSize);
  u16(n.length);
  u16(0);
  out
    ..add(n)
    ..add(packed);
  final cd = out.length;
  u32(0x02014b50);
  u16(20);
  u16(20);
  u16(flags);
  u16(method);
  u16(0);
  u16(0x21);
  u32(0);
  u32(packed.length);
  u32(declaredSize);
  u16(n.length);
  u16(0);
  u16(0);
  u16(0);
  u16(0);
  u32(0);
  u32(0);
  out.add(n);
  final cdSize = out.length - cd;
  u32(0x06054b50);
  u16(0);
  u16(0);
  u16(1);
  u16(1);
  u32(cdSize);
  u32(cd);
  u16(0);
  return out.takeBytes();
}

bool _hasTool(String name) {
  try {
    return Process.runSync('which', [name]).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

void main() {
  test('writer and reader round-trip several routes in order', () {
    final zip = _zip({
      'one.gpx': _gpx('One'),
      'two.gpx': _gpx('Two', points: 50),
      'three.gpx': _gpx('Three'),
    });
    expect(looksLikeZip(zip), isTrue);
    expect(_titles(readZipRoutes(zip)), ['One', 'Two', 'Three']);
  });

  test(
    'the archive passes a real unzip, so other apps can open it',
    () async {
      final dir = Directory.systemTemp.createTempSync('retrail_zip_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final zip = _zip({'a.gpx': _gpx('A'), 'b.gpx': _gpx('B', points: 400)});
      File('${dir.path}/t.zip').writeAsBytesSync(zip);
      final result = await Process.run('python3', [
        '-I',
        '-c',
        'import zipfile,sys; z=zipfile.ZipFile(sys.argv[1]); '
            'assert z.testzip() is None; print(sorted(z.namelist()))',
        '${dir.path}/t.zip',
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      expect(result.stdout, contains("['a.gpx', 'b.gpx']"));
    },
    skip: !_hasTool('python3'),
  );

  for (final tool in ['python3', 'zip']) {
    test(
      'an archive made by $tool reads, data descriptors included',
      () async {
        final dir = Directory.systemTemp.createTempSync('retrail_zip_');
        addTearDown(() => dir.deleteSync(recursive: true));
        File('${dir.path}/a.gpx').writeAsStringSync(_gpx('FromA', points: 300));
        File('${dir.path}/b.gpx').writeAsStringSync(_gpx('FromB', points: 40));
        final result = tool == 'zip'
            ? await Process.run('zip', [
                '-q',
                '-r',
                't.zip',
                'a.gpx',
                'b.gpx',
              ], workingDirectory: dir.path)
            : await Process.run('python3', [
                '-I',
                '-c',
                'import zipfile;z=zipfile.ZipFile("t.zip","w",zipfile.ZIP_DEFLATED);'
                    '[z.write(n) for n in ("a.gpx","b.gpx")];z.close()',
              ], workingDirectory: dir.path);
        expect(result.exitCode, 0, reason: '${result.stderr}');
        final reads = readZipRoutes(
          File('${dir.path}/t.zip').readAsBytesSync(),
        );
        expect(_titles(reads), ['FromA', 'FromB']);
      },
      skip: !_hasTool(tool),
    );
  }

  test('names that repeat get a number, and 21 files are refused', () {
    final zip = writeZip([
      _file('r.gpx', _gpx('A')),
      _file('r.gpx', _gpx('B')),
      _file('r.gpx', _gpx('C')),
    ]);
    expect(_titles(readZipRoutes(zip)), ['A', 'B', 'C']);
    expect(
      () => writeZip([for (var i = 0; i < 21; i++) _file('$i.gpx', _gpx('x'))]),
      throwsArgumentError,
    );
    expect(
      readZipRoutes(
        writeZip([for (var i = 0; i < 20; i++) _file('$i.gpx', _gpx('x'))]),
      ),
      hasLength(20),
    );
  });

  test('names and comments in the archive are never used', () {
    final zip = _zip({
      '../../evil/../x.gpx': _gpx('Safe'),
      '/abs.gpx': _gpx('Abs'),
    });
    expect(_titles(readZipRoutes(zip)), ['Safe', 'Abs']);
  });

  test('folders, __MACOSX and ._ entries are skipped, not listed', () {
    final zip = _zip({
      'rides/': '',
      'rides/a.gpx': _gpx('A'),
      '__MACOSX/rides/._a.gpx': 'junk',
      'rides/._b.gpx': 'junk',
    });
    expect(_titles(readZipRoutes(zip)), ['A']);
  });

  test('a file that is no GPX is one failed row, the others still read', () {
    final zip = _zip({
      'a.gpx': _gpx('A'),
      'note.txt': 'hello',
      'b.gpx': _gpx('B'),
    });
    expect(_titles(readZipRoutes(zip)), ['A', 'x:notGpx', 'B']);
  });

  test('a nested archive reads as not a GPX file', () {
    final inner = _zip({'a.gpx': _gpx('Inner')});
    final outer = writeZip([(name: 'inner.zip', bytes: inner)]);
    expect(_titles(readZipRoutes(outer)), ['x:notGpx']);
  });

  test('an encrypted entry reads as not a GPX file', () {
    final zip = _handmade(packed: utf8.encode(_gpx('S')), method: 0, flags: 1);
    expect(_titles(readZipRoutes(zip)), ['x:notGpx']);
  });

  test('an unknown method reads as not a GPX file', () {
    final zip = _handmade(packed: utf8.encode(_gpx('S')), method: 12);
    expect(_titles(readZipRoutes(zip)), ['x:notGpx']);
  });

  test('a stored entry works', () {
    final zip = _handmade(packed: utf8.encode(_gpx('Plain')), method: 0);
    expect(_titles(readZipRoutes(zip)), ['Plain']);
  });

  test(
    'a ZIP bomb: 1 KB declared, over 20 MB produced, stops as too large',
    () {
      // 25 MB of the same byte deflates to a few KB.
      final big = Uint8List(25 * 1024 * 1024)
        ..fillRange(0, 25 * 1024 * 1024, 0x20);
      final packed = ZLibCodec(raw: true).encode(big);
      expect(packed.length, lessThan(100 * 1024));
      final zip = _handmade(packed: packed, method: 8, declaredSize: 1024);
      final sw = Stopwatch()..start();
      final reads = readZipRoutes(zip);
      expect(_titles(reads), ['x:archiveLimit']);
      expect(sw.elapsedMilliseconds, lessThan(3000));
    },
  );

  test('entries together over 60 MB stop as too large', () {
    // Four 18 MB entries (each under its own cap) of spaces inside a valid GPX shell.
    final filler = ' ' * (18 * 1024 * 1024);
    final entry = '<?xml version="1.0"?><gpx>$filler</gpx>';
    final files = [for (var i = 0; i < 4; i++) _file('$i.gpx', entry)];
    final zip = writeZip(files);
    expect(zip.length, lessThan(maxGpxBytes));
    expect(_titles(readZipRoutes(zip)), ['x:archiveLimit']);
  });

  test('21 file entries is too large, 20 is read', () {
    Uint8List many(int count) {
      final out = BytesBuilder();
      void u16(int v) => out.add([v & 0xff, v >> 8]);
      void u32(int v) =>
          out.add([v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, v >> 24]);
      final body = utf8.encode(_gpx('x'));
      final offsets = <int>[];
      for (var i = 0; i < count; i++) {
        offsets.add(out.length);
        u32(0x04034b50);
        u16(20);
        u16(0);
        u16(0);
        u16(0);
        u16(0x21);
        u32(0);
        u32(body.length);
        u32(body.length);
        u16(5);
        u16(0);
        out
          ..add(utf8.encode('${'$i'.padLeft(2, '0')}.gp'))
          ..add(body);
      }
      final cd = out.length;
      for (var i = 0; i < count; i++) {
        u32(0x02014b50);
        u16(20);
        u16(20);
        u16(0);
        u16(0);
        u16(0);
        u16(0x21);
        u32(0);
        u32(body.length);
        u32(body.length);
        u16(5);
        u16(0);
        u16(0);
        u16(0);
        u16(0);
        u32(0);
        u32(offsets[i]);
        out.add(utf8.encode('${'$i'.padLeft(2, '0')}.gp'));
      }
      final size = out.length - cd;
      u32(0x06054b50);
      u16(0);
      u16(0);
      u16(count);
      u16(count);
      u32(size);
      u32(cd);
      u16(0);
      return out.takeBytes();
    }

    expect(readZipRoutes(many(20)), hasLength(20));
    expect(_titles(readZipRoutes(many(21))), ['x:archiveLimit']);
  });

  test('garbage, truncation and a missing end record never throw', () {
    expect(_titles(readZipRoutes(Uint8List.fromList([1, 2, 3]))), ['x:notGpx']);
    final zip = _zip({'a.gpx': _gpx('A')});
    expect(_titles(readZipRoutes(zip.sublist(0, zip.length - 5))), [
      'x:notGpx',
    ]);
    expect(_titles(readZipRoutes(zip.sublist(0, 40))), ['x:notGpx']);
    final broken = Uint8List.fromList(zip)..[zip.length - 6] = 0xff;
    expect(readZipRoutes(broken), hasLength(1));
  });

  test('a directory that points outside the archive is not a GPX file', () {
    final zip = Uint8List.fromList(_zip({'a.gpx': _gpx('A')}));
    final data = ByteData.sublistView(zip);
    data.setUint32(zip.length - 6, 0x7fffffff, Endian.little); // cd offset
    expect(_titles(readZipRoutes(zip)), ['x:notGpx']);
  });

  test('a local header that points outside reads as not a GPX file', () {
    final zip = Uint8List.fromList(_zip({'a.gpx': _gpx('A')}));
    final data = ByteData.sublistView(zip);
    final cd = data.getUint32(zip.length - 6, Endian.little);
    data.setUint32(cd + 42, 0x00ffffff, Endian.little);
    expect(_titles(readZipRoutes(zip)), ['x:notGpx']);
  });

  test('a corrupt deflate stream reads as not a GPX file', () {
    final zip = _handmade(packed: List.filled(40, 0xff), method: 8);
    expect(_titles(readZipRoutes(zip)), ['x:notGpx']);
  });

  test('an archive over 20 MB is too large before anything is read', () {
    final big = Uint8List(maxGpxBytes + 1)..setAll(0, [0x50, 0x4b, 3, 4]);
    expect(_titles(readZipRoutes(big)), ['x:tooLarge']);
  });
}

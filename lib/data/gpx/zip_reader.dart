import 'dart:convert' show ByteConversionSinkBase;
import 'dart:io' show ZLibDecoder;
import 'dart:typed_data';

import 'gpx_reader.dart';

/// Most file entries read from one archive (#169).
const int maxZipEntries = 20;

/// Most bytes all entries of one archive may inflate to, together.
const int maxZipTotalBytes = 60 * 1024 * 1024;

/// Most entries (folders included) looked at before the archive is refused.
const int _maxListed = 200;

const _eocdSignature = 0x06054b50;
const _centralSignature = 0x02014b50;
const _localSignature = 0x04034b50;
const _eocdMinLength = 22;
const _maxCommentLength = 0xffff;

/// Whether [bytes] start like a ZIP archive (a local file header).
bool looksLikeZip(List<int> bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0x50 &&
    bytes[1] == 0x4b &&
    bytes[2] == 0x03 &&
    bytes[3] == 0x04;

/// Reads every GPX file in the ZIP archive [archive], in memory (#169). Never
/// throws, never writes anything and never uses a name from the archive. One
/// result per file entry; an archive that is no ZIP, or over a limit, is one
/// failure.
List<GpxRead> readZipRoutes(Uint8List archive) {
  if (archive.length > maxGpxBytes) {
    return const [GpxRejected(GpxFailure.tooLarge)];
  }
  try {
    return _read(archive);
  } on _ZipTooLarge {
    return const [GpxRejected(GpxFailure.archiveLimit)];
  } on Object {
    // Anything the archive can do wrong reads as not a GPX file.
    return const [GpxRejected(GpxFailure.notGpx)];
  }
}

List<GpxRead> _read(Uint8List archive) {
  final data = ByteData.sublistView(archive);
  final eocd = _findEndRecord(archive, data);
  if (eocd == null) throw const FormatException('no end record');
  final entryCount = data.getUint16(eocd + 10, Endian.little);
  final directorySize = data.getUint32(eocd + 12, Endian.little);
  final directoryStart = data.getUint32(eocd + 16, Endian.little);
  final disk = data.getUint16(eocd + 4, Endian.little);
  final directoryDisk = data.getUint16(eocd + 6, Endian.little);
  // ZIP64 and split archives are not read.
  if (entryCount == 0xffff ||
      directorySize == 0xffffffff ||
      directoryStart == 0xffffffff ||
      disk != 0 ||
      directoryDisk != 0) {
    throw const FormatException('unsupported archive');
  }
  if (entryCount > _maxListed) throw const _ZipTooLarge();
  if (directoryStart + directorySize > eocd) {
    throw const FormatException('directory outside the archive');
  }

  final entries = <_Entry>[];
  var at = directoryStart;
  for (var i = 0; i < entryCount; i++) {
    if (at + 46 > archive.length ||
        data.getUint32(at, Endian.little) != _centralSignature) {
      throw const FormatException('bad directory entry');
    }
    final nameLength = data.getUint16(at + 28, Endian.little);
    final extraLength = data.getUint16(at + 30, Endian.little);
    final commentLength = data.getUint16(at + 32, Endian.little);
    final end = at + 46 + nameLength + extraLength + commentLength;
    if (end > archive.length) throw const FormatException('bad entry length');
    final name = archive.sublist(at + 46, at + 46 + nameLength);
    if (!_isJunk(name)) {
      entries.add(
        _Entry(
          flags: data.getUint16(at + 8, Endian.little),
          method: data.getUint16(at + 10, Endian.little),
          compressedSize: data.getUint32(at + 20, Endian.little),
          localOffset: data.getUint32(at + 42, Endian.little),
        ),
      );
    }
    at = end;
  }
  if (entries.length > maxZipEntries) throw const _ZipTooLarge();

  var budget = maxZipTotalBytes;
  final reads = <GpxRead>[];
  for (final entry in entries) {
    final bytes = _inflate(archive, data, entry, budget);
    if (bytes == null) {
      reads.add(const GpxRejected(GpxFailure.notGpx));
      continue;
    }
    budget -= bytes.length;
    reads.add(readGpxBytes(bytes));
  }
  return reads;
}

/// The end record: the last signature with room for its comment.
int? _findEndRecord(Uint8List archive, ByteData data) {
  if (archive.length < _eocdMinLength) return null;
  final lowest = (archive.length - _eocdMinLength - _maxCommentLength).clamp(
    0,
    archive.length,
  );
  for (var at = archive.length - _eocdMinLength; at >= lowest; at--) {
    if (data.getUint32(at, Endian.little) != _eocdSignature) continue;
    final commentLength = data.getUint16(at + 20, Endian.little);
    if (at + _eocdMinLength + commentLength == archive.length) return at;
  }
  return null;
}

/// Folders and the clutter a Mac adds. Only looked at as bytes, never used as
/// a path.
bool _isJunk(Uint8List name) {
  if (name.isNotEmpty && name.last == 0x2f) return true; // folder
  final text = String.fromCharCodes(name);
  if (text.startsWith('__MACOSX/')) return true;
  final slash = text.lastIndexOf('/');
  return text.substring(slash + 1).startsWith('._');
}

/// The bytes of [entry], or null when it cannot be read as one file. Throws
/// [_ZipTooLarge] at the first byte over a limit, counted on what is really
/// produced.
Uint8List? _inflate(
  Uint8List archive,
  ByteData data,
  _Entry entry,
  int budget,
) {
  // Bit 0 encrypted, bit 6 strong encryption.
  if (entry.flags & 0x41 != 0) return null;
  final local = entry.localOffset;
  if (local + 30 > archive.length ||
      data.getUint32(local, Endian.little) != _localSignature) {
    return null;
  }
  final start =
      local +
      30 +
      data.getUint16(local + 26, Endian.little) +
      data.getUint16(local + 28, Endian.little);
  final end = start + entry.compressedSize;
  if (end > archive.length) return null;
  final cap = budget < maxGpxBytes ? budget : maxGpxBytes;
  final packed = Uint8List.sublistView(archive, start, end);
  switch (entry.method) {
    case 0:
      if (packed.length > cap) throw const _ZipTooLarge();
      return packed;
    case 8:
      return _inflateCapped(packed, cap);
    default:
      return null;
  }
}

Uint8List? _inflateCapped(Uint8List packed, int cap) {
  final out = BytesBuilder(copy: false);
  final sink = ZLibDecoder(
    raw: true,
  ).startChunkedConversion(_CappedSink(out, cap));
  try {
    const piece = 16 * 1024;
    for (var i = 0; i < packed.length; i += piece) {
      final stop = i + piece < packed.length ? i + piece : packed.length;
      sink.add(Uint8List.sublistView(packed, i, stop));
    }
    sink.close();
  } on _ZipTooLarge {
    rethrow;
  } on Object {
    return null; // does not inflate
  }
  return out.takeBytes();
}

/// Stops the inflate at the first byte over [cap].
class _CappedSink extends ByteConversionSinkBase {
  _CappedSink(this._out, this._cap);

  final BytesBuilder _out;
  final int _cap;

  @override
  void add(List<int> chunk) {
    if (_out.length + chunk.length > _cap) throw const _ZipTooLarge();
    _out.add(chunk);
  }

  @override
  void close() {}
}

class _Entry {
  const _Entry({
    required this.flags,
    required this.method,
    required this.compressedSize,
    required this.localOffset,
  });

  final int flags;
  final int method;
  final int compressedSize;
  final int localOffset;
}

class _ZipTooLarge implements Exception {
  const _ZipTooLarge();
}

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/features/share_route/incoming_route_file.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(AndroidIncomingFileSource.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'files that arrived before listening come first, as cache copies',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'takePending');
        return ['/cache/incoming_routes/a.gpx', '/cache/incoming_routes/b.gpx'];
      });
      final files = await AndroidIncomingFileSource().files.take(2).toList();
      expect(files.map((f) => f.path), [
        '/cache/incoming_routes/a.gpx',
        '/cache/incoming_routes/b.gpx',
      ]);
      expect(files.every((f) => f.isLocalCopy), isTrue);
    },
  );

  test('a file that arrives later is delivered too', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => <Object?>[]);
    final next = AndroidIncomingFileSource().files.first;
    await Future<void>.delayed(Duration.zero);
    await messenger.handlePlatformMessage(
      AndroidIncomingFileSource.channelName,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('fileArrived', '/cache/incoming_routes/c.gpx'),
      ),
      (_) {},
    );
    expect((await next).path, '/cache/incoming_routes/c.gpx');
  });

  test('anything but a path is ignored', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => <Object?>[42, null, '/cache/incoming_routes/d.gpx'],
    );
    final file = await AndroidIncomingFileSource().files.first;
    expect(file.path, '/cache/incoming_routes/d.gpx');
  });

  test(
    'pickFile asks the app\'s own picker, which hands the file back later',
    () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return null;
      });
      await AndroidIncomingFileSource().pickFile();
      expect(calls, ['pickFile']);
    },
  );
}

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:olib_api_plugin/olib_api_plugin.dart';
import 'package:flutter_test/flutter_test.dart';

class Transport implements HttpClientAdapter {
  final calls = <RequestOptions>[];
  String ticket =
      '{"success":1,"file":{"downloadLink":"https://files.invalid/first"}}';
  String contentType = 'application/octet-stream';
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    calls.add(o);
    if (stream != null) await stream.drain();
    if (o.uri.path == '/eapi/user/profile')
      return ResponseBody.fromString('{"success":1,"user":{"id":1}}', 200);
    if (o.uri.path == '/eapi/book/2/abc/file')
      return ResponseBody.fromString(ticket, 200);
    if (o.uri.path == '/first')
      return ResponseBody.fromString(
        '',
        302,
        headers: {
          'location': ['https://cdn.invalid/book'],
        },
      );
    if (o.uri.path == '/book')
      return ResponseBody.fromBytes(
        utf8.encode('test'),
        200,
        headers: {
          'content-type': [contentType],
          'content-length': ['4'],
        },
      );
    throw StateError('Unexpected path');
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Transport t;
  late ZLibraryApi api;
  late Directory dir;
  late File file;
  setUp(() async {
    t = Transport();
    api = ZLibraryApi.inMemory(t);
    expect((await api.loginWithToken('1', 'fixture')).success, isTrue);
    dir = await Directory.systemTemp.createTemp('olib-test');
    file = File('${dir.path}/test.part');
  });
  tearDown(() async {
    api.close();
    if (await file.exists()) await file.delete();
    await dir.delete();
  });
  test(
    'redirect never receives credentials and progress is reported',
    () async {
      int total = 0;
      await api.downloadBook(
        '2',
        'abc',
        file.path,
        onProgress: (n, _) => total = n,
      );
      expect(await file.readAsString(), 'test');
      expect(total, 4);
      expect(t.calls.length, 4);
      for (final c in t.calls.skip(2)) {
        expect(c.headers.containsKey('Cookie'), isFalse);
      }
    },
  );
  test('quota reported without file request', () async {
    t.ticket = '{"success":0,"error":"Daily download limit reached"}';
    await expectLater(
      api.downloadBook('2', 'abc', file.path),
      throwsA(isA<DownloadLimitReachedException>()),
    );
    expect(t.calls.length, 2);
  });
  test('reject non-HTTPS link', () async {
    t.ticket = '{"success":1,"downloadLink":"http://cdn.invalid/book"}';
    await expectLater(
      api.downloadBook('2', 'abc', file.path),
      throwsStateError,
    );
    expect(t.calls.length, 2);
  });
  test('do not save an HTML login or error page as a book', () async {
    t.contentType = 'text/html';
    await expectLater(
      api.downloadBook('2', 'abc', file.path),
      throwsStateError,
    );
    expect(await file.exists(), isFalse);
  });
}

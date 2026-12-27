import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:openclash_client/dashboard_controller.dart';

Future<void> until(bool Function() ready) async {
  for (var i = 0; i < 500 && !ready(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(ready(), isTrue);
}

void main() {
  test('retry delay doubles up to one minute', () {
    expect(List.generate(8, (i) => retryDelay(i).inSeconds), [
      4,
      8,
      16,
      32,
      60,
      60,
      60,
      60,
    ]);
  });

  test(
    'ordered large frames share history and only stalled periodic streams expire',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final sockets = <String, WebSocket>{};
      final c = DashboardController(streamTimeout: const Duration(seconds: 1));
      final listener = server.listen((request) async {
        if (WebSocketTransformer.isUpgradeRequest(request)) {
          sockets[request.uri.path] = await WebSocketTransformer.upgrade(
            request,
          );
          return;
        }
        request.response.write('{"proxies":{}, "providers":{}}');
        await request.response.close();
      });
      Timer? heartbeat;
      try {
        await c.connect('http://127.0.0.1:${server.port}', '');
        await until(() => c.liveStreams.length == 4);
        heartbeat = Timer.periodic(const Duration(milliseconds: 100), (_) {
          sockets['/traffic']!.add('{"up":1,"down":2}');
          sockets['/memory']!.add('{}');
        });
        final frames = <int>[];
        c.updatesFor(DashboardSection.connections).addListener(() {
          if (c.connections.isNotEmpty) frames.add(c.connections.length);
        });
        sockets['/connections']!
          ..add('x' * 70000)
          ..add(
            jsonEncode({
              'connections': List.generate(
                4000,
                (i) => {'id': 'id-$i', 'upload': i},
              ),
            }),
          )
          ..add('{"connections":[{"id":"last"}]}');
        await until(() => frames.length >= 2);
        expect(frames, [4000, 1]);
        expect(c.recentConnections.last, same(c.connections.single));
        expect(c.recentConnections.length, 2001);
        await until(
          () => c.interruptedStreams.containsAll(['/connections', '/memory']),
        );
        expect(c.liveStreams, unorderedEquals(['/logs', '/traffic']));
        await c.setBackgrounded(true);
        expect(c.interruptedStreams, isEmpty);
      } finally {
        heartbeat?.cancel();
        c.dispose();
        for (final socket in sockets.values) {
          await socket.close();
        }
        await listener.cancel();
        await server.close(force: true);
      }
    },
  );

  test(
    'bursts stay bounded, rule requests coalesce and only failed streams recover',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final streams = <String, List<WebSocket>>{};
      final c = DashboardController();
      var requests = 0;
      final listener = server.listen((request) async {
        final path = request.uri.path;
        if (WebSocketTransformer.isUpgradeRequest(request)) {
          final socket = await WebSocketTransformer.upgrade(request);
          (streams[path] ??= []).add(socket);
          return;
        }
        if (path == '/rules') requests++;
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          jsonEncode({
            'proxies': {},
            'providers': {},
            'rules': [
              {'revision': requests},
            ],
          }),
        );
        await request.response.close();
      });
      try {
        await c.connect('http://127.0.0.1:${server.port}', '');
        await until(() => c.liveStreams.length == 4 && c.rules.isNotEmpty);
        await c.ensureRules();
        expect(requests, 1);
        await Future.wait(List.generate(50, (_) => c.loadRules()));
        expect(requests, 2);
        expect(c.rules.single['revision'], 2);
        var updates = 0;
        c.updatesFor(DashboardSection.logs).addListener(() => updates++);
        final logs = streams['/logs']!.single;
        for (var i = 0; i < 3000; i++) {
          logs.add(jsonEncode({'type': 'info', 'payload': 'entry-$i'}));
        }
        await until(
          () => c.logs.isNotEmpty && c.logs.last.message == 'entry-2999',
        );
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(c.logs.length, 1500);
        expect(c.logs.first.message, 'entry-1500');
        expect(updates, inInclusiveRange(1, 60));
        c.clearLogs();
        expect(c.logs, isEmpty);
        await logs.close();
        await until(() => c.interruptedStreams.contains('/logs'));
        c.networkAvailable();
        c.networkAvailable();
        await until(() => c.liveStreams.length == 4);
        expect(streams['/logs'], hasLength(2));
        expect(streams['/connections'], hasLength(1));
        expect(c.interruptedStreams, isEmpty);
        await c.setBackgrounded(true);
        c.networkAvailable();
        expect(c.liveStreams, isEmpty);
      } finally {
        c.dispose();
        for (final socket in streams.values.expand((s) => s)) {
          await socket.close();
        }
        await listener.cancel();
        await server.close(force: true);
      }
    },
  );
}

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sparrowkaizen/core/managers/socket_manager.dart';

void main() {
  test(
    'Assistant connection failures hide credentials and allow retry',
    () async {
      const token = 'sample-assistant+credential%';
      const refreshedToken = 'sample-assistant-refreshed+credential%';
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final manager = SocketManager.withAssistantUri(
        Uri(
          scheme: 'ws',
          host: server.address.address,
          port: server.port,
          path: '/assistant/',
        ),
      );
      addTearDown(() async {
        await manager.disconnect();
        manager.dispose();
        await server.close(force: true);
      });
      final logs = <String>[];
      final originalDebugPrint = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
      addTearDown(() => debugPrint = originalDebugPrint);

      final receivedTokens = <String?>[];
      var allowUpgrade = false;
      server.listen((request) async {
        receivedTokens.add(request.uri.queryParameters['token']);
        if (!allowUpgrade) {
          request.response.statusCode = HttpStatus.serviceUnavailable;
          await request.response.close();
          return;
        }
        final socket = await WebSocketTransformer.upgrade(request);
        socket.listen(socket.add, onDone: socket.close);
      });

      final streamedError = manager.errors.first;
      await expectLater(
        manager.connectAssistantSocket(token: token),
        throwsA(
          isA<WebSocketException>()
              .having((error) => error.httpStatusCode, 'status', 503)
              .having(
                (error) => error.message.contains('token='),
                'message exposes credential query',
                isFalse,
              ),
        ),
      );
      final error = await streamedError;
      expect(manager.status, SocketConnectionStatus.error);
      expect(manager.lastError, same(error));
      for (final diagnostic in [
        logs.join('\n'),
        error.toString(),
        manager.socketUrl ?? '',
      ]) {
        expect(
          diagnostic.contains(token.substring(0, 8)),
          isFalse,
          reason: 'A credential fragment reached a diagnostic surface',
        );
        expect(
          diagnostic.contains(Uri.encodeQueryComponent(token)),
          isFalse,
          reason: 'An encoded credential reached a diagnostic surface',
        );
      }

      allowUpgrade = true;
      final connected = manager.events.firstWhere(
        (event) => event.event == 'assistant_connect',
      );
      await manager.connectAssistantSocket(token: token);
      await connected;
      expect(manager.status, SocketConnectionStatus.connected);
      expect(manager.lastError, isNull);
      final echoed = manager.events.firstWhere(
        (event) => event.event == 'assistant_message',
      );
      manager.sendAssistantMessage('test message');
      expect((await echoed).data, 'test message');

      await manager.connectAssistantSocket(token: token);
      expect(receivedTokens, [token, token]);
      await manager.connectAssistantSocket(token: refreshedToken);
      expect(receivedTokens, [token, token, refreshedToken]);
      expect(manager.status, SocketConnectionStatus.connected);
    },
  );
}

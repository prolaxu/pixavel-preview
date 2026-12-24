import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pixavel_preview/address.dart';
import 'package:pixavel_preview/preview_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('an address is made whole, or refused', () {
    expect(readAddress(' 192.168.1.5:8000 '), 'http://192.168.1.5:8000');
    expect(readAddress('https://shop.test/app/'), 'https://shop.test/app');
    expect(readAddress('localhost:8000'), 'http://localhost:8000');
    for (final wrong in ['', 'my server', 'ftp://a.b', 'http://']) {
      expect(readAddress(wrong), isNull, reason: wrong);
    }
  });

  /// A server whose only page is [label], until it is changed.
  (http.Client, void Function(http.Response Function()? broken, [String label])) server({bool hasApp = true}) {
    var label = 'One';
    http.Response Function()? broken;
    http.Response json(Object body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status);
    return (
      MockClient((request) async {
        if (broken != null) return broken!();
        return request.url.path.endsWith('manifest')
            ? json({
                'schema': 1,
                if (hasApp) 'app': {'title': 'Shop', 'home': 'home'},
                'pages': {'home': label},
              })
            : json({
                'schema': 1,
                'title': 'T',
                'body': {
                  'type': 'text',
                  'props': {
                    'text': {
                      r'$t': [
                        label,
                        ' ',
                        {r'$': 'params.id'},
                      ],
                    },
                  },
                },
              });
      }),
      (now, [next = 'One']) => (broken, label) = (now, next),
    );
  }

  Future<void> second(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pumpAndSettle();
  }

  testWidgets('a page is on screen a second after it was saved, and so is a mistake in it', (tester) async {
    final (client, change) = server();
    await tester.pumpWidget(MaterialApp(home: PreviewScreen('http://a.test', client: client)));
    await tester.pumpAndSettle();
    expect(find.text('One '), findsOneWidget);

    change(null, 'Two');
    await second(tester);
    expect(find.text('Two '), findsOneWidget);

    change(
      () => http.Response(
        jsonEncode({'message': 'no `nmae`', 'exception': 'E', 'file': '/app/OfferPage.php', 'line': 12}),
        500,
      ),
    );
    await second(tester);
    expect(find.textContaining('no `nmae`\nOfferPage.php:12'), findsOneWidget);
    expect(find.text('Two '), findsOneWidget, reason: 'the last one that was right');

    change(null, 'Three');
    await second(tester);
    expect(find.textContaining('nmae'), findsNothing);
    expect(find.text('Three '), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('without an app, its pages are listed and opened with params', (tester) async {
    final (client, change) = server(hasApp: false);
    await tester.pumpWidget(MaterialApp(home: PreviewScreen('http://a.test', client: client)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('home'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'id=7');
    await tester.tap(find.text('Open page'));
    await tester.pumpAndSettle();
    expect(find.text('One 7'), findsOneWidget);
    change(null, 'Two');
    await second(tester);
    expect(find.text('Two 7'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('says so when nobody answers', (tester) async {
    final (client, change) = server();
    change(() => throw http.ClientException('no'));
    await tester.pumpWidget(MaterialApp(home: PreviewScreen('http://a.test', client: client)));
    await tester.pumpAndSettle();
    expect(find.textContaining('does not answer'), findsOneWidget);
    change(null);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('One '), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

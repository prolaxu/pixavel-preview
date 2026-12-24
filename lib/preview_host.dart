import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pixavel_camera/pixavel_camera.dart';
import 'package:pixavel_kit/pixavel_kit.dart';
import 'package:pixavel_maps/pixavel_maps.dart';
import 'package:pixavel_scanner/pixavel_scanner.dart';
import 'package:pixavel_video/pixavel_video.dart';

/// Something wrong on the server, for whoever is writing the page.
class Problem {
  const Problem(this.title, {this.where, this.isAboutPages = false});

  /// Laravel says where it went wrong as long as `APP_DEBUG` is on.
  factory Problem.from(Map body, {required bool isAboutPages}) {
    final file = body['file'];
    return Problem(
      '${body['message']}',
      where: file is String ? '${file.split(RegExp(r'[/\\]')).last}:${body['line']}' : null,
      isAboutPages: isAboutPages,
    );
  }

  final String title;
  final String? where;

  /// It is gone as soon as the pages can be read again.
  final bool isAboutPages;
}

/// Asks the server every second whether a page has changed. The server needs nothing for
/// that but to run.
class PreviewHost extends KitHost {
  PreviewHost(super.server, {super.session, super.client, this.every = const Duration(seconds: 1)})
    : super(plugins: known);

  /// The pieces this app can draw besides Pixavel's own. Add yours.
  static const known = <PixavelPlugin>[
    PixavelCamera(),
    PixavelMaps(appId: 'dev.pixavel.pixavel_preview'),
    PixavelScanner(),
    PixavelVideo(),
  ];

  final Duration every;

  /// What the server said last.
  final ValueNotifier<Map?> manifest = ValueNotifier(null);
  final ValueNotifier<Problem?> problem = ValueNotifier(null);

  static const _path = 'api/pixavel/manifest';
  late final _changes = StreamController<void>.broadcast(onListen: _watch, onCancel: () => _isWatching = false);
  bool _isWatching = false, _isClosed = false;
  String? _last;

  @override
  Stream<void> listen(String topic, Map<String, dynamic> live) =>
      topic == PixavelClient.pagesTopic ? _changes.stream : super.listen(topic, live);

  void close() {
    _isClosed = true;
    unawaited(_changes.close());
  }

  Future<void> _watch() async {
    if (_isWatching) return;
    _isWatching = true;
    while (_isWatching && !_isClosed) {
      await look();
      await Future<void>.delayed(every);
    }
  }

  /// Asks once.
  Future<void> look() async {
    final answer = await super.request('GET', _path, query: {'schema': 1, 'lang': language});
    if (_isClosed) return;
    if (answer.body case final Map body when answer.ok && body['pages'] is Map) {
      if (problem.value?.isAboutPages ?? false) problem.value = null;
      final now = jsonEncode(body);
      if (now == _last) return;
      _last = now;
      manifest.value = body;
      _changes.add(null);
      return;
    }
    // Somebody has to sign in again, and the app sees to that.
    if (answer.status == 401) return;
    problem.value = switch (answer) {
      UiResponse(status: 0) => Problem(
        '$server does not answer. Is it running, and on the same Wi-Fi?',
        isAboutPages: true,
      ),
      UiResponse(body: {'message': final String message} && final Map body) when message.isNotEmpty => Problem.from(
        body,
        isAboutPages: true,
      ),
      UiResponse(status: 200 || 404) => const Problem('There is no Pixavel at this address.', isAboutPages: true),
      _ => Problem('The server answers with an error ${answer.status}.', isAboutPages: true),
    };
  }

  /// What the pages themselves ask for.
  @override
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body}) async {
    final answer = await super.request(method, path, query: query, body: body);
    if (answer.body case {'exception': _} && final Map body when answer.status >= 500 && !_isClosed) {
      problem.value = Problem.from(body, isAboutPages: path.startsWith('api/pixavel/'));
    }
    return answer;
  }
}

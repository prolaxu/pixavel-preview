import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pixavel_kit/pixavel_kit.dart';

import 'preview_host.dart';

/// One server's app, or its pages one by one if it has none, with a button over it for
/// everything that is about previewing.
class PreviewScreen extends StatefulWidget {
  const PreviewScreen(this.server, {this.client, super.key});

  final String server;
  final http.Client? client;

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  PixavelKit? _kit;
  PreviewHost? _host;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _host?.close();
    super.dispose();
  }

  /// Also starts over. Nothing is kept on the phone: a token of one server must never be
  /// sent to another.
  Future<void> _start() async {
    _host?.close();
    setState(() => _kit = _host = null);
    final kit = await PixavelKit.open(
      widget.server,
      vault: MemoryVault(),
      cache: MemoryCache(),
      isPreview: true,
      host: (server, session) => PreviewHost(server, session: session, client: widget.client),
    );
    if (!mounted) return;
    final host = kit.host as PreviewHost;
    await host.look();
    if (!mounted) return host.close();
    setState(() {
      _kit = kit;
      _host = host;
    });
  }

  @override
  Widget build(BuildContext context) {
    final kit = _kit, host = _host;
    if (kit == null || host == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Stack(
      children: [
        ListenableBuilder(
          listenable: host.manifest,
          builder: (context, _) => switch (host.manifest.value) {
            null => Scaffold(
              body: Center(
                child: FilledButton(onPressed: _start, child: const Text('Try again')),
              ),
            ),
            {'app': Map()} => kit.app(),
            final manifest => _Pages(kit, manifest),
          },
        ),
        Positioned(
          right: 0,
          top: MediaQuery.sizeOf(context).height * .4,
          child: _Handle(onTap: _menu),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ValueListenableBuilder(
            valueListenable: host.problem,
            builder: (context, problem, _) => problem == null
                ? const SizedBox.shrink()
                : _ProblemCard(problem, onClose: () => host.problem.value = null),
          ),
        ),
      ],
    );
  }

  Future<void> _menu() async {
    final kit = _kit!, names = _names(_host!.manifest.value);
    final hasApp = _host!.manifest.value?['app'] is Map;
    final chosen = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .7),
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('Start over'),
              onTap: () => Navigator.pop(context, #again),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Another server'),
              onTap: () => Navigator.pop(context, #leave),
            ),
            if (hasApp) ...[
              const Divider(),
              for (final name in names)
                ListTile(
                  leading: const Icon(Icons.article_outlined),
                  title: Text(name),
                  onTap: () => Navigator.pop(context, name),
                ),
            ],
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (chosen) {
      case #again:
        unawaited(_start());
      case #leave:
        Navigator.of(context).pop();
      case final String name:
        final params = await askParams(context, name);
        if (params != null) kit.show(name, params);
    }
  }
}

List<String> _names(Map? manifest) =>
    [for (final name in (manifest?['pages'] as Map? ?? const {}).keys) '$name']..sort();

/// `id=7&kind=open`, as a page gets it from the one that opens it. Null when it was
/// thought better of.
Future<Map<String, dynamic>?> askParams(BuildContext context, String page) {
  var typed = '';
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (context) {
      void open() => Navigator.pop(context, <String, dynamic>{...Uri.splitQueryString(typed.trim())});
      return AlertDialog(
        title: Text(page),
        content: TextField(
          autofocus: true,
          autocorrect: false,
          onChanged: (text) => typed = text,
          onSubmitted: (_) => open(),
          decoration: const InputDecoration(labelText: 'Params, if it needs any', hintText: 'id=7'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: open, child: const Text('Open page')),
        ],
      );
    },
  );
}

/// The pages of a server that has no app of its own: they go into one that exists.
class _Pages extends StatefulWidget {
  const _Pages(this.kit, this.manifest);
  final PixavelKit kit;
  final Map manifest;

  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> {
  late final PixavelClient _client = widget.kit.openClient();

  @override
  void initState() {
    super.initState();
    _client.watchDesign(_changed);
  }

  @override
  void dispose() {
    _client.unwatchDesign(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) => Pixavel(
    client: _client,
    child: MaterialApp(
      navigatorKey: widget.kit.navigatorKey,
      theme: Theme.of(context),
      home: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Pages')),
          body: ListView(
            children: [
              for (final name in _names(widget.manifest))
                ListTile(
                  title: Text(name),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final params = await askParams(context, name);
                    if (params != null) widget.kit.show(name, params);
                  },
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Handle extends StatelessWidget {
  const _Handle({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Preview menu',
    child: Material(
      color: Colors.black54,
      borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
        child: const SizedBox(width: 32, height: 56, child: Icon(Icons.more_vert, color: Colors.white)),
      ),
    ),
  );
}

class _ProblemCard extends StatelessWidget {
  const _ProblemCard(this.problem, {required this.onClose});
  final Problem problem;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.errorContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .3),
                  child: SingleChildScrollView(
                    child: SelectionArea(
                      child: Text(
                        problem.where == null ? problem.title : '${problem.title}\n${problem.where}',
                        style: TextStyle(color: colors.onErrorContainer),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: Icon(Icons.close, color: colors.onErrorContainer),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

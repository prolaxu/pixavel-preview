import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'address.dart';
import 'preview_screen.dart';

/// Asks for the server, and remembers the last ones.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  static const _key = 'preview/servers', _most = 5;

  final _address = TextEditingController();
  List<String> _servers = const [];
  String? _wrong;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final servers = (await SharedPreferences.getInstance()).getStringList(_key) ?? const [];
    if (!mounted) return;
    setState(() => _servers = servers);
    if (_address.text.isEmpty && servers.isNotEmpty) _address.text = servers.first;
  }

  Future<void> _keep(List<String> servers) async {
    setState(() => _servers = servers);
    await (await SharedPreferences.getInstance()).setStringList(_key, servers);
  }

  Future<void> _open(String typed) async {
    final server = readAddress(typed);
    setState(() => _wrong = server == null ? 'Type an address like 192.168.1.5:8000' : null);
    if (server == null) return;
    await _keep([server, ..._servers.where((other) => other != server)].take(_most).toList());
    if (mounted) await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PreviewScreen(server)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Pixavel Preview', style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  const Text('See your pages change while you write them.'),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _address,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    textInputAction: TextInputAction.go,
                    onSubmitted: _open,
                    decoration: InputDecoration(
                      labelText: 'Address of your server',
                      hintText: '192.168.1.5:8000',
                      errorText: _wrong,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: () => _open(_address.text), child: const Text('Open')),
                  const SizedBox(height: 24),
                  for (final server in _servers)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.history),
                      title: Text(server, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => _open(server),
                      trailing: IconButton(
                        tooltip: 'Forget',
                        icon: const Icon(Icons.close),
                        onPressed: () => _keep(_servers.where((other) => other != server).toList()),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'On your computer, run\n\nphp artisan pixavel:preview\n\nand type the address it shows. '
                    'Phone and computer have to be on the same Wi-Fi.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

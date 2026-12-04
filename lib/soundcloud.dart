import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

Uri? publicSoundCloudLink(String input) {
  final uri = Uri.tryParse(input.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443) {
    return null;
  }
  final segments = uri.pathSegments
      .where((segment) => segment.isNotEmpty)
      .toList();
  final isShortLink = uri.host == 'on.soundcloud.com';
  if (isShortLink) {
    if (segments.length != 1) return null;
  } else {
    if (uri.host != 'soundcloud.com' && uri.host != 'www.soundcloud.com') {
      return null;
    }
    final isPlaylist = segments.length == 3 && segments[1] == 'sets';
    if (segments.length != 2 && !isPlaylist) return null;
  }
  if (segments.any(
    (segment) => !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(segment),
  )) {
    return null;
  }
  return Uri.https(
    isShortLink ? 'on.soundcloud.com' : 'soundcloud.com',
    '/${segments.join('/')}',
  );
}

bool isSoundCloudWidget(Uri? source) =>
    source != null &&
    source.scheme == 'https' &&
    source.host == 'w.soundcloud.com' &&
    source.userInfo.isEmpty &&
    source.port == 443 &&
    source.path == '/player/';

Uri soundCloudWidgetFromEmbed(String html) {
  final source = RegExp(
    r'''<iframe\b[^>]*\s+src\s*=\s*["']([^"']+)["']''',
    caseSensitive: false,
  ).firstMatch(html)?.group(1);
  final widget = Uri.tryParse((source ?? '').replaceAll('&amp;', '&'));
  if (!isSoundCloudWidget(widget)) {
    throw const FormatException('Unexpected SoundCloud widget URL');
  }
  return widget!;
}

Future<Uri> _loadWidget(Uri link) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final endpoint = Uri.https('soundcloud.com', '/oembed', {
      'format': 'json',
      'url': link.toString(),
      'auto_play': 'false',
    });
    final request = await client.getUrl(endpoint);
    request.followRedirects = false;
    final response = await request.close().timeout(const Duration(seconds: 10));
    if (response.statusCode != HttpStatus.ok) {
      throw const FormatException('SoundCloud widget unavailable');
    }
    final body = <int>[];
    await for (final chunk in response.timeout(const Duration(seconds: 10))) {
      if (body.length + chunk.length > 64 * 1024) {
        throw const FormatException('SoundCloud response too large');
      }
      body.addAll(chunk);
    }
    final payload = jsonDecode(utf8.decode(body));
    if (payload is! Map<String, dynamic> || payload['html'] is! String) {
      throw const FormatException('Missing SoundCloud widget');
    }
    return soundCloudWidgetFromEmbed(payload['html'] as String);
  } finally {
    client.close(force: true);
  }
}

class SoundCloudScreen extends StatefulWidget {
  const SoundCloudScreen({super.key});

  @override
  State<SoundCloudScreen> createState() => _SoundCloudScreenState();
}

class _SoundCloudScreenState extends State<SoundCloudScreen> {
  final _input = TextEditingController();
  WebViewController? _webView;
  Uri? _link;
  bool _loading = false;
  String? _error;

  Future<void> _openPlayer() async {
    if (_loading) return;
    final link = publicSoundCloudLink(_input.text);
    if (link == null) {
      setState(
        () => _error = 'Вставь HTTPS-ссылку на трек или плейлист SoundCloud.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _link = link;
      _loading = true;
      _error = null;
      _webView = null;
    });

    try {
      final widget = await _loadWidget(link);
      if (!mounted) return;
      final controller = WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) =>
              !request.isMainFrame ||
                  isSoundCloudWidget(Uri.tryParse(request.url))
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
          onWebResourceError: (error) {
            if (mounted && error.isForMainFrame == true) {
              setState(() => _error = 'Не удалось загрузить плеер SoundCloud.');
            }
          },
        ),
      );
      await controller.loadRequest(widget);
      if (mounted) setState(() => _webView = controller);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'SoundCloud не предоставил плеер для этой ссылки.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openSource(Uri link) async {
    try {
      if (await launchUrl(link, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) setState(() => _error = 'Не удалось открыть SoundCloud.');
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SoundCloud')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _input,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                onSubmitted: (_) => _openPlayer(),
                decoration: const InputDecoration(
                  labelText: 'Ссылка на трек или плейлист',
                  hintText: 'https://soundcloud.com/…',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: _loading ? null : _openPlayer,
                child: const Text('Открыть плеер'),
              ),
              if (_loading) const LinearProgressIndicator(),
              if (_error case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(error),
                ),
              if (_link case final link?)
                TextButton.icon(
                  onPressed: () => _openSource(link),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Открыть на SoundCloud'),
                ),
              if (_webView case final controller?)
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: WebViewWidget(controller: controller),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

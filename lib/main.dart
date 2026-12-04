import 'dart:math' as math;

import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'music_library.dart';

const _ink = Color(0xFF101222);
const _panel = Color(0xFF1C2037);
const _text = Color(0xFFF2F0FF);
const _muted = Color(0xFFB8BCDB);
const _accent = Color(0xFFD7F78B);
const _violet = Color(0xFF9B90F1);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'io.github.joiveser.kontur_player.playback',
    androidNotificationChannelName: 'Воспроизведение',
    androidNotificationOngoing: true,
  );
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());
  final library = MusicLibrary(AudioPlayer());
  runApp(KonturApp(library: library));
  await library.initialize();
}

class KonturApp extends StatelessWidget {
  const KonturApp({super.key, required this.library});

  final MusicLibrary library;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Контур',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _ink,
        navigationBarTheme: NavigationBarThemeData(
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected) ? _accent : _muted,
            ),
          ),
        ),
        colorScheme: const ColorScheme.dark(
          surface: _panel,
          onSurface: _text,
          primary: _accent,
          onPrimary: _ink,
          secondary: _violet,
        ),
      ),
      home: MusicHome(library: library),
    );
  }
}

class MusicHome extends StatefulWidget {
  const MusicHome({super.key, required this.library});

  final MusicLibrary library;

  @override
  State<MusicHome> createState() => _MusicHomeState();
}

class _MusicHomeState extends State<MusicHome> with WidgetsBindingObserver {
  int _tab = 0;
  String _query = '';

  MusicLibrary get _library => widget.library;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _library.flush();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _library,
      builder: (context, _) {
        final current = _library.current;
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _header(),
                if (_library.working)
                  const LinearProgressIndicator(minHeight: 2),
                if (_library.error case final error?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 8),
                    child: Text(
                      error,
                      style: const TextStyle(color: Color(0xFFFFB4AB)),
                    ),
                  ),
                Expanded(
                  child: switch (_tab) {
                    0 => _home(current),
                    1 => _collection(),
                    _ => _history(),
                  },
                ),
              ],
            ),
          ),
          bottomNavigationBar: ColoredBox(
            color: _ink,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (current != null)
                  _MiniPlayer(
                    track: current,
                    library: _library,
                    onOpen: () => _openPlayer(context),
                  ),
                NavigationBar(
                  backgroundColor: _ink,
                  indicatorColor: _panel,
                  selectedIndex: _tab,
                  onDestinationSelected: (tab) => setState(() => _tab = tab),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.graphic_eq),
                      label: 'Главная',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.library_music_outlined),
                      label: 'Медиатека',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.history),
                      label: 'История',
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header() {
    final title = ['Контур', 'Медиатека', 'История'][_tab];
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 16, 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.3,
              ),
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Импорт аудио',
            onPressed: _library.ready && !_library.working
                ? _library.importAudio
                : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }

  Widget _home(Track? current) {
    final tracks = _library.tracks;
    return ListView(
      key: const PageStorageKey('home'),
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
      children: [
        _Cover(
          seed: current?.title ?? 'Контур',
          child: Padding(
            padding: const EdgeInsets.all(21),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  current?.title ?? 'Твоя музыка',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: !_library.ready || _library.working
                      ? null
                      : current == null
                      ? _library.importAudio
                      : () => _openPlayer(context),
                  icon: Icon(current == null ? Icons.add : Icons.graphic_eq),
                  label: Text(
                    current == null ? 'Добавить аудио' : 'Открыть плеер',
                  ),
                ),
              ],
            ),
          ),
        ),
        if (tracks.isNotEmpty) ...[
          const SizedBox(height: 24),
          const _SectionTitle('Недавно добавленные'),
          for (final track in tracks.reversed.take(6))
            _TrackTile(
              track: track,
              active: track == current,
              onTap: () => _library.select(track),
            ),
        ],
      ],
    );
  }

  Widget _collection() {
    final tracks = _library.tracks;
    final results = tracks.where(
      (track) => track.title.toLowerCase().contains(_query),
    );
    return ListView(
      key: const PageStorageKey('collection'),
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
      children: [
        if (tracks.isEmpty)
          const _EmptyMessage('Здесь появятся импортированные треки.')
        else ...[
          TextFormField(
            initialValue: _query,
            onChanged: (query) =>
                setState(() => _query = query.trim().toLowerCase()),
            decoration: const InputDecoration(
              hintText: 'Поиск по медиатеке',
              prefixIcon: Icon(Icons.search),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(18)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (results.isEmpty) const _EmptyMessage('Совпадений нет.'),
          for (final track in results)
            _TrackTile(
              track: track,
              active: track == _library.current,
              onTap: () => _library.select(track),
            ),
        ],
      ],
    );
  }

  Widget _history() {
    final history = _library.history;
    return ListView(
      key: const PageStorageKey('history'),
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
      children: [
        if (history.isEmpty)
          const _EmptyMessage(
            'Время прослушивания появится после воспроизведения.',
          )
        else ...[
          DecoratedBox(
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Время прослушивания',
                    style: TextStyle(color: _muted),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _time(_library.totalListened),
                    style: const TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      color: _accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const _SectionTitle('По трекам'),
          for (final track in history)
            _TrackTile(
              track: track,
              active: track == _library.current,
              detail: _time(_library.listenedTo(track)),
              onTap: () => _library.select(track),
            ),
        ],
      ],
    );
  }

  void _openPlayer(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _PlayerScreen(library: _library),
      ),
    );
  }
}

class _PlayerScreen extends StatelessWidget {
  const _PlayerScreen({required this.library});

  final MusicLibrary library;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: library,
      builder: (context, _) {
        final track = library.current;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Плеер'),
            backgroundColor: _ink,
            actions: [
              IconButton(
                tooltip: 'Очередь',
                onPressed: () => _showQueue(context),
                icon: const Icon(Icons.queue_music),
              ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 490),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
                  children: [
                    _Cover(seed: track?.title ?? 'Контур', ratio: 1),
                    const SizedBox(height: 24),
                    Text(
                      track?.title ?? 'Выбери трек в очереди',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (library.error case final error?)
                      Text(
                        error,
                        style: const TextStyle(color: Color(0xFFFFB4AB)),
                      ),
                    const SizedBox(height: 12),
                    _Timeline(library: library),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Предыдущий трек',
                          onPressed: library.player.hasPrevious
                              ? () => library.skip(next: false)
                              : null,
                          icon: const Icon(
                            Icons.skip_previous_rounded,
                            size: 34,
                          ),
                        ),
                        const SizedBox(width: 20),
                        _PlayButton(library: library, large: true),
                        const SizedBox(width: 20),
                        IconButton(
                          tooltip: 'Следующий трек',
                          onPressed: library.player.hasNext
                              ? () => library.skip(next: true)
                              : null,
                          icon: const Icon(Icons.skip_next_rounded, size: 34),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showQueue(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        minChildSize: 0.38,
        initialChildSize: 0.58,
        maxChildSize: 0.9,
        builder: (context, controller) => ListenableBuilder(
          listenable: library,
          builder: (context, _) => SafeArea(
            top: false,
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
              children: [
                const _SectionTitle('Очередь'),
                for (final track in library.tracks)
                  _TrackTile(
                    track: track,
                    active: track == library.current,
                    onTap: () => library.select(track),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Timeline extends StatefulWidget {
  const _Timeline({required this.library});

  final MusicLibrary library;

  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  double? _dragMs;

  @override
  Widget build(BuildContext context) {
    final player = widget.library.player;
    return StreamBuilder<Duration?>(
      stream: player.durationStream,
      initialData: player.duration,
      builder: (context, durationSnapshot) {
        final duration = durationSnapshot.data ?? Duration.zero;
        final maximum = math.max(duration.inMilliseconds, 1).toDouble();
        return StreamBuilder<Duration>(
          stream: player.positionStream,
          initialData: player.position,
          builder: (context, positionSnapshot) {
            final current = positionSnapshot.data ?? Duration.zero;
            final value = (_dragMs ?? current.inMilliseconds.toDouble())
                .clamp(0.0, maximum)
                .toDouble();
            return Column(
              children: [
                Slider(
                  max: maximum,
                  value: value,
                  onChanged: duration > Duration.zero
                      ? (position) => setState(() => _dragMs = position)
                      : null,
                  onChangeEnd: (position) async {
                    await widget.library.seek(
                      Duration(milliseconds: position.round()),
                    );
                    if (mounted) setState(() => _dragMs = null);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_time(Duration(milliseconds: value.round()))),
                      Text(_time(duration)),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({
    required this.track,
    required this.library,
    required this.onOpen,
  });

  final Track track;
  final MusicLibrary library;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      child: Material(
        color: _panel,
        borderRadius: BorderRadius.circular(19),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onOpen,
          leading: const Icon(Icons.graphic_eq, color: _accent),
          title: Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: _PlayButton(library: library),
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.library, this.large = false});

  final MusicLibrary library;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final player = library.player;
    final playing =
        player.playing && player.processingState != ProcessingState.completed;
    return IconButton.filled(
      tooltip: playing ? 'Пауза' : 'Воспроизвести',
      onPressed: library.working ? null : library.toggle,
      style: large
          ? IconButton.styleFrom(minimumSize: const Size.square(68))
          : null,
      icon: Icon(
        playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
        size: large ? 38 : 24,
      ),
    );
  }
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({
    required this.track,
    required this.active,
    required this.onTap,
    this.detail,
  });

  final Track track;
  final bool active;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 3),
      onTap: onTap,
      leading: Container(
        width: 43,
        height: 43,
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          active ? Icons.graphic_eq : Icons.audio_file_outlined,
          color: active ? _accent : _violet,
        ),
      ),
      title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: detail == null
          ? null
          : Text(detail!, style: const TextStyle(color: _muted)),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      title,
      style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
    ),
  );
}

class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(message, style: const TextStyle(color: _muted, fontSize: 16)),
  );
}

class _Cover extends StatelessWidget {
  const _Cover({required this.seed, this.ratio = 1.45, this.child});

  final String seed;
  final double ratio;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: ratio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: CustomPaint(
          painter: _SignalArt(
            seed.codeUnits.fold(0, (value, unit) => value + unit),
          ),
          child: child ?? const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _SignalArt extends CustomPainter {
  const _SignalArt(this.seed);

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final gradient = LinearGradient(
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
      colors: [
        const Color(0xFF211B45),
        Color.lerp(const Color(0xFF265265), _violet, (seed % 13) / 26)!,
      ],
    );
    canvas.drawRect(bounds, Paint()..shader = gradient.createShader(bounds));

    final unit = size.shortestSide;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit / 165;
    canvas.save();
    canvas.translate(size.width * 0.77, size.height * 0.29);
    canvas.rotate(0.21 + (seed % 9) * 0.03);
    for (var line = 1; line <= 13; line++) {
      final width = unit * (0.16 + line * 0.08);
      final height = width * 0.67;
      paint.color = _accent.withValues(alpha: 0.54 - line * 0.027);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: width, height: height),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SignalArt oldDelegate) => oldDelegate.seed != seed;
}

String _time(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return hours == 0 ? '$minutes:$seconds' : '$hours:$minutes:$seconds';
}

import 'dart:math' as math;

import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'dot_artwork.dart';
import 'music_library.dart';
import 'soundcloud.dart';

const _ink = Color(0xFF080808);
const _panel = Color(0xFF151515);
const _border = Color(0xFF262626);
const _text = Color(0xFFF5F3EF);
const _muted = Color(0xFFA3A3A3);
const _accent = Color(0xFFF4F2ED);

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
        colorScheme: const ColorScheme.dark(
          surface: _panel,
          onSurface: _text,
          primary: _accent,
          onPrimary: _ink,
          secondary: _muted,
          surfaceContainerHighest: _border,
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

  void _showTab(int tab) => setState(() => _tab = tab);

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
                    1 => _collection(search: false),
                    2 => _collection(search: true),
                    _ => _history(),
                  },
                ),
              ],
            ),
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 3, 16, 7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (current != null)
                  _MiniPlayer(
                    track: current,
                    library: _library,
                    onOpen: () => _openPlayer(context),
                  ),
                _Dock(selected: _tab, onSelect: _showTab),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header() {
    final title = ['контур.', 'Медиатека', 'Поиск', 'История'][_tab];
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 7, 18, 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: _tab == 0 ? 25 : 29,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.0,
              ),
            ),
          ),
          if (_tab == 1)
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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        const AspectRatio(
          aspectRatio: 1.72,
          child: DotArtwork(motif: ArtworkMotif.feature),
        ),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    current?.title ?? 'Твоя музыка',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      height: 1.04,
                      letterSpacing: -1.5,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    current == null
                        ? 'Добавь треки из файлов'
                        : 'Сейчас в плеере',
                    style: const TextStyle(color: _muted, fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            IconButton.filled(
              tooltip: current == null ? 'Добавить аудио' : 'Открыть плеер',
              style: IconButton.styleFrom(
                minimumSize: const Size.square(58),
                iconSize: 28,
              ),
              onPressed: !_library.ready || _library.working
                  ? null
                  : current == null
                  ? _library.importAudio
                  : () => _openPlayer(context),
              icon: Icon(
                current == null ? Icons.add_rounded : Icons.play_arrow_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              flex: 6,
              child: _HomeTile(
                label: 'Медиатека',
                value: 'Файлы: ${tracks.length}',
                motif: ArtworkMotif.records,
                onTap: () => _showTab(1),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 5,
              child: _HomeTile(
                label: 'Прослушано',
                value: _time(_library.totalListened),
                motif: ArtworkMotif.pulse,
                onTap: () => _showTab(3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const _SectionTitle('Недавние'),
        if (tracks.isEmpty)
          const _EmptyMessage('Новые треки появятся здесь.')
        else
          for (final track in tracks.reversed.take(6))
            _TrackTile(
              track: track,
              active: track == current,
              onTap: () => _library.select(track),
            ),
      ],
    );
  }

  Widget _collection({required bool search}) {
    final tracks = _library.tracks;
    final needle = _query.trim().toLowerCase();
    final results = tracks.where(
      (track) => !search || track.title.toLowerCase().contains(needle),
    );
    return ListView(
      key: PageStorageKey(search ? 'search' : 'collection'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        if (search) ...[
          TextFormField(
            initialValue: _query,
            onChanged: (query) => setState(() => _query = query),
            decoration: const InputDecoration(
              hintText: 'Название трека',
              prefixIcon: Icon(Icons.search),
              filled: true,
              fillColor: _panel,
              border: OutlineInputBorder(
                borderSide: BorderSide.none,
                borderRadius: BorderRadius.all(Radius.circular(14)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: const Icon(Icons.cloud_outlined),
            title: const Text('SoundCloud'),
            subtitle: const Text('Открыть трек или плейлист по ссылке'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _openSoundCloud,
          ),
          const SizedBox(height: 12),
        ],
        if (tracks.isEmpty)
          const _EmptyMessage('В медиатеке пока нет треков.')
        else ...[
          const _SectionTitle('Треки'),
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

  Future<void> _openSoundCloud() async {
    if (_library.player.playing) await _library.player.pause();
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SoundCloudScreen()));
  }
}

class _Dock extends StatelessWidget {
  const _Dock({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  static const destinations = [
    (Icons.graphic_eq_rounded, 'Главная'),
    (Icons.folder_outlined, 'Файлы'),
    (Icons.search_rounded, 'Поиск'),
    (Icons.history_rounded, 'История'),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: const BorderSide(color: _border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          children: [
            for (final (index, (icon, label)) in destinations.indexed)
              Expanded(
                child: Semantics(
                  selected: selected == index,
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: () => onSelect(index),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: selected == index
                          ? BoxDecoration(
                              color: _border,
                              borderRadius: BorderRadius.circular(15),
                            )
                          : null,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: 21,
                            color: selected == index ? _text : _muted,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            label,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11,
                              color: selected == index ? _text : _muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HomeTile extends StatelessWidget {
  const _HomeTile({
    required this.label,
    required this.value,
    required this.motif,
    required this.onTap,
  });

  final String label;
  final String value;
  final ArtworkMotif motif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _panel,
      borderRadius: BorderRadius.circular(13),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 65,
                width: double.infinity,
                child: DotArtwork(motif: motif),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(value, style: const TextStyle(fontSize: 12, color: _muted)),
            ],
          ),
        ),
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
            leading: IconButton(
              tooltip: 'Свернуть плеер',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
            ),
            automaticallyImplyLeading: false,
            centerTitle: true,
            title: const Text('Сейчас играет', style: TextStyle(fontSize: 14)),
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
                    AspectRatio(
                      aspectRatio: 1,
                      child: _TrackArtwork(title: track?.title ?? 'Контур'),
                    ),
                    const SizedBox(height: 19),
                    Text(
                      track?.title ?? 'Выбери трек в очереди',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                      ),
                    ),
                    if (track != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          track.extension.toUpperCase(),
                          style: const TextStyle(color: _muted, fontSize: 13),
                        ),
                      ),
                    if (library.error case final error?)
                      Text(
                        error,
                        style: const TextStyle(color: Color(0xFFFFB4AB)),
                      ),
                    const SizedBox(height: 12),
                    _Timeline(library: library),
                    const SizedBox(height: 16),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: _panel,
                        borderRadius: BorderRadius.circular(23),
                        border: Border.all(color: _border),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            IconButton(
                              tooltip: 'Предыдущий трек',
                              onPressed: library.player.hasPrevious
                                  ? () => library.skip(next: false)
                                  : null,
                              icon: const Icon(
                                Icons.skip_previous_rounded,
                                size: 30,
                              ),
                            ),
                            _PlayButton(library: library, large: true),
                            IconButton(
                              tooltip: 'Следующий трек',
                              onPressed: library.player.hasNext
                                  ? () => library.skip(next: true)
                                  : null,
                              icon: const Icon(
                                Icons.skip_next_rounded,
                                size: 30,
                              ),
                            ),
                          ],
                        ),
                      ),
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
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 5,
                    ),
                  ),
                  child: Slider(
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
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _time(Duration(milliseconds: value.round())),
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                      Text(
                        _time(duration),
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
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
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: _panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: const BorderSide(color: _border),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          onTap: onOpen,
          leading: SizedBox.square(
            dimension: 39,
            child: _TrackArtwork(title: track.title, small: true),
          ),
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
    return IconButton(
      tooltip: playing ? 'Пауза' : 'Воспроизвести',
      onPressed: library.working ? null : library.toggle,
      style: IconButton.styleFrom(minimumSize: Size.square(large ? 55 : 42)),
      icon: Icon(
        playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
        size: large ? 40 : 24,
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
      dense: true,
      minVerticalPadding: 5,
      onTap: onTap,
      selected: active,
      selectedColor: _text,
      leading: SizedBox.square(
        dimension: 43,
        child: _TrackArtwork(title: track.title, small: true),
      ),
      title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        track.extension.toUpperCase(),
        style: const TextStyle(color: _muted, fontSize: 11),
      ),
      trailing: detail == null
          ? (active ? const Icon(Icons.graphic_eq_rounded, size: 19) : null)
          : Text(detail!, style: const TextStyle(color: _muted, fontSize: 12)),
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
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
    ),
  );
}

class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Text(message, style: const TextStyle(color: _muted, fontSize: 14)),
  );
}

class _TrackArtwork extends StatelessWidget {
  const _TrackArtwork({required this.title, this.small = false});

  final String title;
  final bool small;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(small ? 7 : 13),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF303030), Color(0xFF101010)],
        ),
      ),
      child: DotArtwork(
        motif: ArtworkMotif.track,
        seed: title.codeUnits.fold(
          0,
          (value, unit) => (value * 31 + unit) % 997,
        ),
      ),
    ),
  );
}

String _time(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return hours == 0 ? '$minutes:$seconds' : '$hours:$minutes:$seconds';
}

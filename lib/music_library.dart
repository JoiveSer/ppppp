import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';

import 'listening_clock.dart';

class Track {
  const Track({required this.id, required this.name, required this.extension});

  final String id;
  final String name;
  final String extension;

  String get title => name.replaceFirst(RegExp(r'\.[^.]+$'), '');

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'extension': extension,
  };
}

class MusicLibrary extends ChangeNotifier {
  MusicLibrary(this.player);

  static const supportedTypes = ['mp3', 'm4a', 'aac', 'wav', 'flac'];

  final AudioPlayer player;
  final _tracks = <Track>[];
  final _listened = <String, int>{};
  final _clock = ListeningClock();
  final _stopwatch = Stopwatch()..start();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  late final Directory _directory;
  Future<void> _write = Future.value();
  int _unsavedMs = 0;
  bool working = false;
  bool ready = false;
  String? error;

  List<Track> get tracks => List.unmodifiable(_tracks);
  Track? get current {
    final index = player.currentIndex;
    return index != null && index < _tracks.length ? _tracks[index] : null;
  }

  Duration listenedTo(Track track) =>
      Duration(milliseconds: _listened[track.id] ?? 0);

  Duration get totalListened => Duration(
    milliseconds: _listened.values.fold(0, (total, value) => total + value),
  );

  List<Track> get history =>
      _tracks.where((track) => listenedTo(track) > Duration.zero).toList()
        ..sort((a, b) => listenedTo(b).compareTo(listenedTo(a)));

  File _fileFor(Track track) =>
      File('${_directory.path}/${track.id}.${track.extension}');

  File get _index => File('${_directory.path}/library.json');

  AudioSource _sourceFor(Track track) => AudioSource.uri(
    _fileFor(track).uri,
    tag: MediaItem(id: track.id, title: track.title, artist: 'Локальный файл'),
  );

  Future<void> initialize() async {
    await _run('Не удалось открыть медиатеку', () async {
      final support = await getApplicationSupportDirectory();
      _directory = await Directory(
        '${support.path}/audio',
      ).create(recursive: true);
      if (await _index.exists()) {
        final data =
            jsonDecode(await _index.readAsString()) as Map<String, dynamic>;
        for (final item in data['tracks'] as List<dynamic>) {
          final track = Track(
            id: item['id'] as String,
            name: item['name'] as String,
            extension: item['extension'] as String,
          );
          if (await _fileFor(track).exists()) {
            _tracks.add(track);
          }
        }
        _listened.addAll(Map<String, int>.from(data['listened'] as Map));
      }

      _subscriptions.addAll([
        player.currentIndexStream.listen((_) {
          _clock.reset();
          unawaited(flush());
          notifyListeners();
        }),
        player.playerStateStream.listen((state) {
          if (!state.playing ||
              state.processingState != ProcessingState.ready) {
            _clock.reset();
            unawaited(flush());
          }
          notifyListeners();
        }),
        player.positionStream.listen(_recordPosition),
        player.errorStream.listen((_) {
          error = 'Не удалось воспроизвести файл';
          notifyListeners();
        }),
      ]);
      ready = true;
      if (_tracks.isNotEmpty) {
        await player.setAudioSources(
          _tracks.map(_sourceFor).toList(),
          preload: false,
        );
      }
    });
  }

  Future<void> importAudio() =>
      _run('Не удалось импортировать аудио', () async {
        if (!ready) return;
        final selection = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: supportedTypes,
          allowMultiple: true,
          withData: false,
        );
        if (selection == null) return;

        final imported = <Track>[];
        try {
          for (final item in selection.files) {
            final extension = item.extension?.toLowerCase();
            final path = item.path;
            if (extension == null ||
                !supportedTypes.contains(extension) ||
                path == null) {
              continue;
            }
            final track = Track(
              id: '${DateTime.now().microsecondsSinceEpoch}-${imported.length}',
              name: item.name,
              extension: extension,
            );
            final temporaryFile = File('${_fileFor(track).path}.part');
            try {
              await File(path).copy(temporaryFile.path);
              await temporaryFile.rename(_fileFor(track).path);
            } finally {
              if (await temporaryFile.exists()) await temporaryFile.delete();
            }
            imported.add(track);
          }
          if (imported.isEmpty) {
            error = 'В выборе нет доступных аудиофайлов';
            return;
          }
          final wasEmpty = _tracks.isEmpty;
          _tracks.addAll(imported);
          try {
            await _save();
          } catch (_) {
            _tracks.removeWhere(imported.contains);
            rethrow;
          }

          if (wasEmpty) {
            await player.setAudioSources(
              _tracks.map(_sourceFor).toList(),
              preload: false,
            );
          } else {
            await player.addAudioSources(imported.map(_sourceFor).toList());
          }
        } finally {
          for (final track in imported.where(
            (track) => !_tracks.contains(track),
          )) {
            await _fileFor(track).delete();
          }
        }
      });

  Future<void> select(Track track) => _run('Не удалось открыть трек', () async {
    final index = _tracks.indexOf(track);
    if (index < 0) return;
    _clock.reset();
    if (player.sequence.length != _tracks.length) {
      await player.setAudioSources(
        _tracks.map(_sourceFor).toList(),
        initialIndex: index,
      );
    } else {
      await player.seek(Duration.zero, index: index);
    }
    _startPlayback();
  });

  Future<void> toggle() =>
      _run('Не удалось управлять воспроизведением', () async {
        if (_tracks.isEmpty) return;
        if (player.playing &&
            player.processingState != ProcessingState.completed) {
          await player.pause();
          return;
        }
        if (player.processingState == ProcessingState.completed) {
          _clock.reset();
          await player.seek(Duration.zero, index: player.currentIndex);
        }
        _startPlayback();
      });

  Future<void> seek(Duration position) =>
      _run('Не удалось перемотать трек', () async {
        _clock.reset();
        await player.seek(position);
      });

  Future<void> skip({required bool next}) =>
      _run('Не удалось переключить трек', () async {
        _clock.reset();
        if (next) {
          await player.seekToNext();
        } else {
          await player.seekToPrevious();
        }
      });

  void _startPlayback() {
    unawaited(
      player.play().catchError((Object _) {
        error = 'Не удалось воспроизвести файл';
        notifyListeners();
      }),
    );
  }

  void _recordPosition(Duration position) {
    final track = current;
    if (track == null ||
        !player.playing ||
        player.processingState != ProcessingState.ready) {
      _clock.reset();
      return;
    }
    final elapsed = _clock
        .sample(track.id, position, _stopwatch.elapsed)
        .inMilliseconds;
    if (elapsed == 0) return;
    _listened.update(
      track.id,
      (value) => value + elapsed,
      ifAbsent: () => elapsed,
    );
    _unsavedMs += elapsed;
    if (_unsavedMs >= 5000) unawaited(flush());
  }

  Future<void> flush() async {
    final pending = _unsavedMs;
    if (pending == 0) return;
    _unsavedMs = 0;
    try {
      await _save();
    } catch (_) {
      _unsavedMs += pending;
      error = 'Не удалось сохранить историю';
    }
    notifyListeners();
  }

  Future<void> _save() {
    final snapshot = jsonEncode({'tracks': _tracks, 'listened': _listened});
    final next = _write.then((_) async {
      final temporaryFile = File('${_index.path}.tmp');
      await temporaryFile.writeAsString(snapshot, flush: true);
      await temporaryFile.rename(_index.path);
    });
    _write = next.catchError((Object _) {});
    return next;
  }

  Future<void> _run(String failure, Future<void> Function() action) async {
    if (working) return;
    working = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } catch (_) {
      error = failure;
    } finally {
      working = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(player.dispose());
    super.dispose();
  }
}

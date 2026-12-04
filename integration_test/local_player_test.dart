import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kontur_player/main.dart' as app;

class _FixturePicker extends FilePicker {
  _FixturePicker(this.file);

  final PlatformFile file;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    expect(type, FileType.custom);
    expect(allowedExtensions, contains('wav'));
    return FilePickerResult([file]);
  }
}

Uint8List _wavFixture() {
  const rate = 16000;
  const samples = rate * 12;
  const dataSize = samples * 2;
  final bytes = Uint8List(44 + dataSize);
  final header = ByteData.sublistView(bytes);
  bytes.setRange(0, 4, 'RIFF'.codeUnits);
  header.setUint32(4, bytes.length - 8, Endian.little);
  bytes.setRange(8, 16, 'WAVEfmt '.codeUnits);
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, 1, Endian.little);
  header.setUint32(24, rate, Endian.little);
  header.setUint32(28, rate * 2, Endian.little);
  header.setUint16(32, 2, Endian.little);
  header.setUint16(34, 16, Endian.little);
  bytes.setRange(36, 40, 'data'.codeUnits);
  header.setUint32(40, dataSize, Endian.little);
  return bytes;
}

Future<void> _waitFor(WidgetTester tester, bool Function() condition) async {
  final elapsed = Stopwatch()..start();
  while (!condition() && elapsed.elapsed < const Duration(seconds: 17)) {
    await tester.pump(const Duration(milliseconds: 120));
  }
  expect(condition(), isTrue);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('imports audio, plays it and records listening time', (
    tester,
  ) async {
    final temporary = await Directory.systemTemp.createTemp('kontur-ci-');
    final name = 'Fixture ${DateTime.now().microsecondsSinceEpoch}';
    final bytes = _wavFixture();
    final file = await File('${temporary.path}/$name.wav').writeAsBytes(bytes);
    final previousPicker = FilePicker.platform;
    FilePicker.platform = _FixturePicker(
      PlatformFile(name: '$name.wav', path: file.path, size: bytes.length),
    );
    addTearDown(() async {
      FilePicker.platform = previousPicker;
      await temporary.delete(recursive: true);
    });

    await app.main();
    await tester.pumpAndSettle();
    final library = tester
        .widget<app.KonturApp>(find.byType(app.KonturApp))
        .library;
    expect(library.ready, isTrue);
    await tester.tap(find.byTooltip('Добавить аудио'));
    await _waitFor(
      tester,
      () => library.tracks.any((track) => track.title == name),
    );
    await _waitFor(tester, () => !library.working);
    expect(library.error, isNull);
    await tester.tap(find.text('Файлы'));
    await tester.pumpAndSettle();
    final importedRow = find.descendant(
      of: find.byKey(const PageStorageKey<String>('collection')),
      matching: find.widgetWithText(ListTile, name),
    );
    expect(importedRow, findsOneWidget);
    await tester.tap(importedRow);

    await _waitFor(
      tester,
      () => library.player.position >= const Duration(seconds: 2),
    );
    final track = library.tracks.singleWhere((track) => track.title == name);
    expect(library.current, track);
    await _waitFor(tester, () => library.listenedTo(track) > Duration.zero);
    await tester.tap(find.byTooltip('Пауза'));
    await _waitFor(tester, () => !library.player.playing);
    await library.flush();
    expect(library.error, isNull);

    await tester.tap(find.text('История'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const PageStorageKey<String>('history')),
        matching: find.widgetWithText(ListTile, name),
      ),
      findsOneWidget,
    );
  });
}

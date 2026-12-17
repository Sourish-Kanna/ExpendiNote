import 'dart:io';
import 'dart:typed_data';

import 'package:expend_note/utils/file_export_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.directory);

  final String directory;

  @override
  Future<String?> getDownloadsPath() async => directory;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory downloads;
  late PathProviderPlatform originalPathProvider;

  setUp(() async {
    originalPathProvider = PathProviderPlatform.instance;
    downloads = await Directory.systemTemp.createTemp('file_export_helper_');
    PathProviderPlatform.instance = _FakePathProvider(downloads.path);
  });

  tearDown(() async {
    PathProviderPlatform.instance = originalPathProvider;
    await downloads.delete(recursive: true);
  });

  test('saves binary bytes without text conversion', () async {
    final bytes = Uint8List.fromList([0, 255, 1, 128]);

    final savedPath = await FileExportHelper.saveBytesToDownloads(
      'binary.dat',
      bytes,
    );

    expect(
      p.normalize(savedPath.replaceAll('/', Platform.pathSeparator)),
      p.join(downloads.path, 'ExpendiNote', 'binary.dat'),
    );
    expect(await File(savedPath).readAsBytes(), bytes);
  });

  test('keeps the string-saving API UTF-8 compatible', () async {
    const content = 'Résumé\n';

    final savedPath = await FileExportHelper.saveToDownloads(
      'notes.txt',
      content,
    );

    expect(
      p.normalize(savedPath.replaceAll('/', Platform.pathSeparator)),
      p.join(downloads.path, 'ExpendiNote', 'notes.txt'),
    );
    expect(await File(savedPath).readAsBytes(), [
      82,
      195,
      169,
      115,
      117,
      109,
      195,
      169,
      10,
    ]);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:stars/core/api_config.dart';

void main() {
  test('pemilih server hanya memakai nama, tanpa alamat', () {
    final List<String> labels = ApiConfig.servers
        .map((ApiServer server) => server.label)
        .toList();

    expect(labels, <String>['Utama', 'Backup', 'adb']);
    for (final String label in labels) {
      expect(label.contains('.'), isFalse);
      expect(label.contains(':'), isFalse);
      expect(label.contains('http'), isFalse);
    }
  });

  test('normalizeUrl merapikan origin untuk server manual', () {
    expect(
      ApiConfig.normalizeUrl('187.53.134.179:4000'),
      'http://187.53.134.179:4000',
    );
    expect(
      ApiConfig.normalizeUrl('https://api.starsgroup.id/path?x=1'),
      'https://api.starsgroup.id',
    );
    expect(ApiConfig.normalizeUrl(''), isNull);
    expect(ApiConfig.normalizeUrl('ftp://server'), isNull);
  });
}

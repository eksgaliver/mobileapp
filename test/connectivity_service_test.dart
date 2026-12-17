import 'package:flutter_test/flutter_test.dart';
import 'package:stars/core/connectivity_service.dart';

void main() {
  final ConnectivityService service = ConnectivityService.instance;

  setUp(service.resetForTest);
  tearDown(service.resetForTest);

  test('offline lalu online menaikkan epoch tepat sekali', () {
    expect(service.status, ConnectionStatus.unknown);

    service.noteUnreachable();
    expect(service.isOffline, isTrue);
    expect(service.epoch, 0);

    service.noteReachable();
    expect(service.isOnline, isTrue);
    expect(service.epoch, 1);

    // Online berulang tidak boleh memicu reload tambahan.
    service.noteReachable();
    expect(service.epoch, 1);
  });

  test('kegagalan beruntun tetap offline tanpa epoch baru', () {
    service.noteUnreachable();
    service.noteUnreachable();
    expect(service.isOffline, isTrue);
    expect(service.epoch, 0);
  });
}

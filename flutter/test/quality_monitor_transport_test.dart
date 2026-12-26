import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

final _sessionId = UuidValue('00000000-0000-0000-0000-000000000000');

class _FakeFFI implements FFI {
  @override
  UuidValue get sessionId => _sessionId;

  @override
  late final FfiModel ffiModel = FfiModel(WeakReference(this));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('delay-only packets preserve video FPS including real zero', () {
    final ffi = _FakeFFI();
    final monitor = QualityMonitorModel(WeakReference(ffi));
    monitor.updateQualityStatus({'fps': '{"0":29}', 'speed': '20kB/s'});
    monitor.updateQualityStatus({'fps': '{}', 'delay': '7'});
    expect(monitor.data.fps, '29');
    expect(monitor.data.delay, '7');
    monitor.updateQualityStatus({'fps': '{"0":0}'});
    monitor.updateQualityStatus({'fps': '{}', 'delay': '4'});
    expect(monitor.data.fps, '0');
    ffi.ffiModel.pi.currentDisplay = 1;
    monitor.updateQualityStatus({'fps': '{}', 'delay': '3'});
    expect(monitor.data.fps, isNull);
  });
  test('the quality monitor names the WebRTC transport only on web', () {
    final ffi = _FakeFFI();
    ffi.ffiModel.cachedPeerData.streamType = 'WebRTC';
    final model = QualityMonitorModel(WeakReference(ffi));
    // Off the web the session tab's tooltip already names the transport.
    expect(isWeb, isFalse);
    expect(model.webrtcTransport, isNull);
  });
}

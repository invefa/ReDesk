import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Orientation;

enum RemoteOrientation { system, landscape, portrait }

RemoteOrientation nextRemoteOrientation(Orientation current) =>
    current == Orientation.landscape
        ? RemoteOrientation.portrait
        : RemoteOrientation.landscape;

Future<void> applyRemoteOrientation(RemoteOrientation orientation) {
  switch (orientation) {
    case RemoteOrientation.system:
      return SystemChrome.setPreferredOrientations(const <DeviceOrientation>[]);
    case RemoteOrientation.landscape:
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        return const MethodChannel('mChannel')
            .invokeMethod<void>('remote_sensor_landscape');
      }
      return SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    case RemoteOrientation.portrait:
      return SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.portraitUp,
      ]);
  }
}

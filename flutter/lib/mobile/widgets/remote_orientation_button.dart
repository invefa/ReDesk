import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/gesture_labels.dart';
import 'package:flutter_hbb/models/remote_orientation.dart';

class RemoteOrientationButton extends StatelessWidget {
  const RemoteOrientationButton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final orientation = MediaQuery.orientationOf(context);
    final landscape = orientation == Orientation.landscape;
    return IconButton(
      color: IconTheme.of(context).color,
      tooltip: translateGesture(
          landscape ? 'Switch to portrait' : 'Switch to landscape'),
      icon: Icon(landscape
          ? Icons.stay_current_portrait
          : Icons.stay_current_landscape),
      onPressed: () async {
        final target =
            nextRemoteOrientation(orientation);
        await applyRemoteOrientation(target);
      },
    );
  }
}

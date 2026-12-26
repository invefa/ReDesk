import '../ui/strings.dart';
import '../widgets/session_recovery.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_hbb/models/session_actions.dart';
import 'package:flutter_hbb/mobile/ui/effects.dart';
import '../widgets/quality_float.dart';
import '../../models/operation_preferences.dart';
import '../ui/menu.dart';
import '../ui/cursor_fade.dart';
import '../widgets/display_panel.dart';
import '../widgets/rd_ui.dart';
import '../../common/widgets/keyboard_shortcuts/shortcut_constants.dart';
import 'dart:async';
import '../widgets/session_controls.dart';
import '../../models/control_pad_settings.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common/shared_state.dart';
import 'package:flutter_hbb/common/widgets/toolbar.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/mobile/widgets/floating_mouse.dart';
import 'package:flutter_hbb/mobile/widgets/floating_mouse_widgets.dart';
import 'package:flutter_hbb/mobile/widgets/floating_control_pad.dart';
import 'package:flutter_hbb/mobile/widgets/gesture_help.dart';
import 'package:flutter_hbb/models/chat_model.dart';
import 'package:flutter_keyboard_visibility/flutter_keyboard_visibility.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../common.dart';
import '../../common/widgets/overlay.dart';
import '../../common/widgets/dialog.dart';
import '../../common/widgets/remote_input.dart';
import '../../models/input_model.dart';
import '../../models/model.dart';
import '../../models/platform_model.dart';
import '../../models/pointer_follow_settings.dart';
import '../../models/remote_orientation.dart';
import '../../models/shortcut_model.dart';
import '../../utils/image.dart';

import '../widgets/custom_scale_widget.dart';

final initText = '1' * 1024;

// Workaround for Android (default input method, Microsoft SwiftKey keyboard) when using physical keyboard.
// When connecting a physical keyboard, `KeyEvent.physicalKey.usbHidUsage` are wrong is using Microsoft SwiftKey keyboard.
// https://github.com/flutter/flutter/issues/159384
// https://github.com/flutter/flutter/issues/159383
void _disableAndroidSoftKeyboard({bool? isKeyboardVisible}) {
  if (isAndroid) {
    if (isKeyboardVisible != true) {
      // `enable_soft_keyboard` will be set to `true` when clicking the keyboard icon, in `openKeyboard()`.
      gFFI.invokeMethod("enable_soft_keyboard", false);
    }
  }
}

bool handleMobileLocalKeyEvent(KeyEvent event,
    {required bool remoteFocused, required InputModel inputModel}) {
  if (event is KeyUpEvent && inputModel.isViewOnly) {
    // View-only skips normal modifier cleanup; stale physical keys would
    // otherwise look like touch selections in the input helper.
    inputModel.handleKeyUpEventModifiers(event);
  }
  if (!remoteFocused &&
      event is KeyUpEvent &&
      const [
        PhysicalKeyboardKey.controlLeft,
        PhysicalKeyboardKey.controlRight,
        PhysicalKeyboardKey.altLeft,
        PhysicalKeyboardKey.altRight,
        PhysicalKeyboardKey.shiftLeft,
        PhysicalKeyboardKey.shiftRight,
        PhysicalKeyboardKey.metaLeft,
        PhysicalKeyboardKey.metaRight,
      ].contains(event.physicalKey)) {
    // Local UI may consume key-ups while the remote input path still owns
    // the modifiers pressed before focus moved.
    inputModel.handleKeyEvent(event);
  }
  return false;
}

class RemotePage extends StatefulWidget {
  RemotePage(
      {Key? key,
      required this.id,
      this.loginMethod = '',
      this.password,
      this.isSharedPassword,
      this.forceRelay})
      : super(key: key);

  final String id;
  final String loginMethod;
  final String? password;
  final bool? isSharedPassword;
  final bool? forceRelay;

  @override
  State<RemotePage> createState() => _RemotePageState(id);
}

class _RemotePageState extends State<RemotePage> with WidgetsBindingObserver {
  Timer? _timer;
  Timer? _immersiveTimer;
  Timer? _backWindow;
  bool _voiceAvailable = false;

  Future<void> _loadVoiceSupport() async {
    try {
      final supported =
          await gFFI.invokeMethod('get_value', 'KEY_IS_SUPPORT_VOICE_CALL');
      if (mounted && supported == true)
        _updateToolbar(() => _voiceAvailable = true);
    } catch (error) {
      debugPrint('Voice capability unavailable: $error');
    }
  }

  final _togglePanel = ValueNotifier<int>(0);
  final _pad = ControlPadSettings.instance;
  final _panelKey = GlobalKey<_KeyHelpToolsState>();
  final _controlBounds = ValueNotifier<List<Rect>>(const []);
  final _panelHeight = ValueNotifier<EdgeInsets>(EdgeInsets.zero);
  final _inputObstacle = ValueNotifier<Rect?>(null);
  void _panelChanged(EdgeInsets height, Rect? floating) {
    if (!mounted) return;
    _inputObstacle.value = floating;
    _panelHeight.value = height;
    SessionOverlayState.instance.keyboardPanel.value = height;
  }

  void _restoreImmersive() {
    _immersiveTimer?.cancel();
    if (!isAndroid) return;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _immersiveTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted)
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    });
  }

  void _handleBack() {
    if (MediaQuery.viewInsetsOf(context).bottom > 0 &&
        _mobileFocusNode.hasFocus) {
      _mobileFocusNode.unfocus();
      SystemChannels.textInput.invokeMethod('TextInput.hide');
      return;
    }
    if (_showGestureHelp) {
      _updateToolbar(() => _showGestureHelp = false);
      return;
    }
    if (!_pad.locked) {
      _pad.setLocked(true);
      return;
    }
    if (_backWindow?.isActive == true) {
      _backWindow?.cancel();
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      _sessionMenu();
      return;
    }
    const window = Duration(seconds: 2);
    _backWindow = Timer(window, () {
      _backWindow = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(rdText('再按一次返回退出会话')),
        duration: window,
        behavior: SnackBarBehavior.floating));
  }

  RelativeRect _menuPosition(BuildContext anchor, int count) {
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject() as RenderBox;
    final button = anchor.findRenderObject() as RenderBox;
    final rect =
        button.localToGlobal(Offset.zero, ancestor: overlay) & button.size;
    final media = MediaQuery.of(context);
    final bottom =
        overlay.size.height - media.viewInsets.bottom - media.padding.bottom;
    final height = (count * 40.0 + 16).clamp(
        0.0, (bottom - media.padding.top - 16).clamp(0.0, double.infinity));
    final y = rect.bottom + height <= bottom
        ? rect.bottom
        : (rect.top - height).clamp(media.padding.top, double.infinity);
    return RelativeRect.fromRect(
        Rect.fromLTWH(rect.left, y, rect.width, 0), Offset.zero & overlay.size);
  }

  bool _showGestureHelp = false;
  double _panScale = 1;
  bool _tuckToolbar = false;
  String _value = '';
  Orientation? _currentOrientation;
  final _uniqueKey = UniqueKey();
  Timer? _iosKeyboardWorkaroundTimer;

  final _blockableOverlayState = BlockableOverlayState();
  Timer? _orientationTimer;
  final _toolbarRevision = ValueNotifier<int>(0);

  final keyboardVisibilityController = KeyboardVisibilityController();
  late final StreamSubscription<bool> keyboardSubscription;
  final FocusNode _mobileFocusNode = FocusNode();
  final FocusNode _physicalFocusNode = FocusNode();
  var _showEdit = false; // use soft keyboard

  Worker? _waylandKeyboardGateWorker;
  bool _waylandKeyboardGateInitialized = false;

  InputModel get inputModel => gFFI.inputModel;
  SessionID get sessionId => gFFI.sessionId;

  final TextEditingController _textController =
      TextEditingController(text: initText);

  _RemotePageState(String id) {
    initSharedStates(id);
    gFFI.chatModel.voiceCallStatus.value = VoiceCallStatus.notStarted;
    gFFI.dialogManager.loadMobileActionsOverlayVisible();
  }

  @override
  void initState() {
    super.initState();
    if (isAndroid) _loadVoiceSupport();
    OperationPreferences.instance.enter(widget.id);
    _pad.addListener(_onToolbarSettingsChanged);
    gFFI.ffiModel.updateEventListener(sessionId, widget.id);
    gFFI.ffiModel.mobileInterrupt = _suspendRemoteInput;
    gFFI.ffiModel.mobileDialog = _recovery.reset;
    gFFI.ffiModel.mobileFailure = (message) {
      if (!mounted) return;
      if (!_recovery.active) {
        gFFI.qualityMonitorModel.resetSamples();
        gFFI.dialogManager.dismissAll();
        final c = gFFI.canvasModel;
        if (_hasFrame)
          _savedView = (c.size, gFFI.ffiModel.rect, Offset(c.x, c.y), c.scale);
      }
      _recovery.failed(message);
    };
    if (isAndroid) {
      _network = const EventChannel('redesk/network')
          .receiveBroadcastStream()
          .listen((available) {
        if (available is bool) _recovery.network(available);
      }, onError: (Object error) => debugPrint('Network monitor: $error'));
    }
    gFFI.start(
      widget.id,
      loginMethod: widget.loginMethod,
      password: widget.password,
      isSharedPassword: widget.isSharedPassword,
      forceRelay: widget.forceRelay,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: []);
      gFFI.dialogManager
          .showLoading(translate('Connecting...'), onCancel: closeConnection);
    });
    WakelockManager.enable(_uniqueKey);
    _physicalFocusNode.requestFocus();
    HardwareKeyboard.instance.addHandler(_handleLocalKeyEvent);
    gFFI.inputModel.listenToMouse(true);
    gFFI.qualityMonitorModel.resetSamples();
    gFFI.qualityMonitorModel.checkShowQualityMonitor(sessionId);
    keyboardSubscription =
        keyboardVisibilityController.onChange.listen(onSoftKeyboardChanged);
    gFFI.chatModel
        .changeCurrentKey(MessageKey(widget.id, ChatModel.clientModeID));
    _blockableOverlayState.applyFfi(gFFI);
    gFFI.imageModel.addCallbackOnFirstImage((String peerId) {
      if (!mounted) return;
      _hasFrame = true;
      _interrupted = false;
      final view = _savedView;
      _savedView = null;
      if (view != null &&
          view.$1 == gFFI.canvasModel.size &&
          view.$2 == gFFI.ffiModel.rect) {
        gFFI.canvasModel.restoreMobileView(view.$3, view.$4);
      }
      _recovery.reset();
      _resumeRemoteInput();
      gFFI.recordingModel
          .updateStatus(bind.sessionGetIsRecording(sessionId: gFFI.sessionId));
      if (gFFI.recordingModel.start) {
        showToast(translate('Automatically record outgoing sessions'));
      }
      _disableAndroidSoftKeyboard(
          isKeyboardVisible: keyboardVisibilityController.isVisible);
      // Seed shortcut action callbacks once the session is ready, so that
      // global keyboard shortcuts work even if the user never opens the
      // toolbar menu. The returned list is intentionally discarded — the
      // side effect of registering callbacks (inside toolbarControls) is
      // what we want here.
      if (mounted) {
        toolbarControls(context, widget.id, gFFI);
        // Mobile has no DesktopTabController, so tab-switch shortcuts will
        // log a no-handler debug line if a user binds one.
        registerSessionShortcutActions(gFFI);
        gFFI.shortcutModel.register('mobile_keyboard', () {
          if (mounted) openKeyboard();
        });
        gFFI.shortcutModel.register('mobile_panel', () {
          if (mounted) openKeyboard(panelOnly: true);
        });
        gFFI.shortcutModel.register('mobile_layout', () {
          if (!mounted) return;
          final data = panelData(_pad);
          final slot = panelSlot(
              data, MediaQuery.orientationOf(context) == Orientation.landscape);
          data[slot] = (data[slot] + 1) % data['profiles'].length;
          _pad.saveLayouts(data);
          showToast(data['profiles'][data[slot]]['name']);
        });
        gFFI.shortcutModel.register(kShortcutActionToggleToolbar, () {
          if (!mounted) return;
          _togglePanel.value++;
        });
        _registerMobileChatShortcut();
        registerToolbarShortcuts(context, widget.id, gFFI);
      }
    });
    WidgetsBinding.instance.addObserver(this);

    inputModel.keyboardInputAllowed = true;

    // Wayland sessions may use clipboard-based text input on the controlled side.
    // Require explicit user confirmation before allowing soft-keyboard and
    // clipboard-assisted text input. Physical keyboard events are not gated here.
    _waylandKeyboardGateWorker = ever(gFFI.ffiModel.pi.isSet, (bool isSet) {
      if (isSet) {
        _initWaylandKeyboardGateIfNeeded();
      }
    });
    if (gFFI.ffiModel.pi.isSet.value) {
      _initWaylandKeyboardGateIfNeeded();
    }
  }

  @override
  Future<void> dispose() async {
    _orientationTimer?.cancel();
    _backWindow?.cancel();
    _immersiveTimer?.cancel();
    _timer?.cancel();
    gFFI.ffiModel
      ..mobileInterrupt = null
      ..mobileDialog = null
      ..mobileFailure = null;
    _network?.cancel();
    _inputEpoch.dispose();
    _recovery.dispose();
    _pad.panMode = false;
    _controlBounds.dispose();
    _inputObstacle.dispose();
    _panelHeight.dispose();
    SessionOverlayState.instance.keyboardPanel.value = EdgeInsets.zero;
    SessionOverlayState.instance.updateToolbar(null, Size.zero);
    _togglePanel.dispose();
    _toolbarRevision.dispose();
    _pad.removeListener(_onToolbarSettingsChanged);
    OperationPreferences.instance.leave();
    HardwareKeyboard.instance.removeHandler(_handleLocalKeyEvent);
    WidgetsBinding.instance.removeObserver(this);
    // Close the session up-front. `gFFI.close()` below only calls `sessionClose`
    // after several awaits (canvas save, image update, the `enable_soft_keyboard`
    // platform call), so if the app is backgrounded while this page is disposing,
    // dispose can be suspended before reaching it and the connection is never torn
    // down. The reconnect then re-attaches to the leaked session and is stuck on
    // "Connecting...". Dispatching it here makes teardown happen synchronously on
    // pop; the `sessionClose` in `gFFI.close()` becomes a no-op once removed.
    unawaited(bind.sessionClose(sessionId: sessionId));
    if (isAndroid) {
      unawaited(applyRemoteOrientation(RemoteOrientation.system));
    }
    // https://github.com/flutter/flutter/issues/64935
    super.dispose();
    gFFI.dialogManager.hideMobileActionsOverlay(store: false);
    gFFI.inputModel.listenToMouse(false);
    gFFI.imageModel.disposeImage();
    gFFI.cursorModel.disposeImages();
    await gFFI.invokeMethod("enable_soft_keyboard", true);
    _mobileFocusNode.dispose();
    _physicalFocusNode.dispose();
    clearWaylandKeyboardPromptSuppressedForConnection(sessionId.toString());
    _waylandKeyboardGateWorker?.dispose();
    inputModel.keyboardInputAllowed = true;
    await gFFI.close();
    _timer?.cancel();
    _iosKeyboardWorkaroundTimer?.cancel();
    gFFI.dialogManager.dismissAll();
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
        overlays: SystemUiOverlay.values);
    WakelockManager.disable(_uniqueKey);
    await keyboardSubscription.cancel();
    removeSharedStates(widget.id);
    // `on_voice_call_closed` should be called when the connection is ended.
    // The inner logic of `on_voice_call_closed` will check if the voice call is active.
    // Only one client is considered here for now.
    gFFI.chatModel.onVoiceCallClosed("End connection");
  }

  final _padState = GlobalKey<FloatingControlPadState>();
  final _inputEpoch = ValueNotifier<int>(0);
  final _pointers = <int>{};
  StreamSubscription<dynamic>? _network;
  bool _interrupted = false, _restoreIme = false, _hasFrame = false;
  (Size, Object?, Offset, double)? _savedView;
  late final _recovery = SessionRecovery(() {
    gFFI.ffiModel.reconnect(gFFI.dialogManager, sessionId, false, silent: true);
  });
  bool get _allowIme =>
      mounted && !_interrupted && _recovery.foreground && !_editingControls;

  void _suspendRemoteInput({bool disconnected = true}) {
    if (!mounted) return;
    _interrupted |= disconnected;
    _restoreIme |= _showEdit && keyboardVisibilityController.isVisible;
    _timer?.cancel();
    _iosKeyboardWorkaroundTimer?.cancel();
    _immersiveTimer?.cancel();
    for (final pointer in _pointers.toList()) {
      WidgetsBinding.instance.cancelPointer(pointer);
    }
    _pointers.clear();
    _inputEpoch.value++;
    _padState.currentState?.interruptInput();
    _panelKey.currentState?.release();
    inputModel.resetModifiers();
    if (_showEdit ||
        _mobileFocusNode.hasFocus ||
        gFFI.chatModel.inputNode.hasFocus) {
      _mobileFocusNode.unfocus();
      gFFI.chatModel.inputNode.unfocus();
      SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    }
    _updateToolbar(() {
      _showEdit = false;
      _tuckToolbar = false;
    });
  }

  void _resumeRemoteInput() {
    if (!_allowIme || !_restoreIme) return;
    _restoreIme = false;
    if (rdEffects.option('retryIme') == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_allowIme && !keyboardVisibilityController.isVisible)
          openKeyboard();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _recovery.visibility(true);
      _restoreImmersive();
      _resumeRemoteInput();
      trySyncClipboard();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backWindow?.cancel();
      if (_recovery.foreground) {
        _recovery.visibility(false);
        _suspendRemoteInput(disconnected: false);
      }
    }
  }

  // For client side
  // When switching from other app to this app, try to sync clipboard.
  void trySyncClipboard() {
    gFFI.invokeMethod("try_sync_clipboard");
  }

  bool _shouldGateKeyboardForWayland() {
    if (!(isAndroid || isIOS)) return false;
    final pi = gFFI.ffiModel.pi;
    return pi.platform == kPeerPlatformLinux && pi.isWayland;
  }

  void _initWaylandKeyboardGateIfNeeded() {
    if (!mounted) return;
    if (_waylandKeyboardGateInitialized) return;
    if (!_shouldGateKeyboardForWayland()) return;

    _waylandKeyboardGateInitialized = true;

    final allowWaylandKeyboard =
        mainGetPeerBoolOptionSync(widget.id, kPeerOptionAllowWaylandKeyboard);
    if (!shouldShowWaylandKeyboardPrompt(
      connectionId: sessionId.toString(),
      isWaylandPeer: _shouldGateKeyboardForWayland(),
      allowWaylandKeyboardRemembered: allowWaylandKeyboard,
    )) {
      inputModel.keyboardInputAllowed = true;
      return;
    }

    inputModel.keyboardInputAllowed = false;

    // Ensure soft keyboard is not active before user confirms.
    _showEdit = false;
    gFFI.invokeMethod("enable_soft_keyboard", false);
    _mobileFocusNode.unfocus();
    _physicalFocusNode.requestFocus();
    setState(() {});
  }

  void onSoftKeyboardChanged(bool visible) {
    if (!_allowIme) return;
    _restoreImmersive();
    if (_editingControls) return;
    _tuckToolbar = visible;
    if (!visible) {
      // [pi.version.isNotEmpty] -> check ready or not, avoid login without soft-keyboard
      if (gFFI.chatModel.chatWindowOverlayEntry == null &&
          gFFI.ffiModel.pi.version.isNotEmpty) {
        gFFI.invokeMethod("enable_soft_keyboard", false);
      }

      // Workaround for iOS: physical keyboard input fails after virtual keyboard is hidden
      // https://github.com/flutter/flutter/issues/39900
      // https://github.com/rustdesk/rustdesk/discussions/11843#discussioncomment-13499698 - Virtual keyboard issue
      if (isIOS) {
        _iosKeyboardWorkaroundTimer?.cancel();
        _iosKeyboardWorkaroundTimer = Timer(Duration(milliseconds: 100), () {
          if (!mounted || gFFI.chatModel.inputNode.hasFocus) return;
          _physicalFocusNode.unfocus();
          _iosKeyboardWorkaroundTimer = Timer(Duration(milliseconds: 50), () {
            if (!mounted || gFFI.chatModel.inputNode.hasFocus) return;
            _physicalFocusNode.requestFocus();
          });
        });
      }
    } else {
      _iosKeyboardWorkaroundTimer?.cancel();
      _iosKeyboardWorkaroundTimer = null;
    }
    _updateToolbar(() {});
  }

  void _handleIOSSoftKeyboardInput(String newValue) {
    var oldValue = _value;
    _value = newValue;
    var i = newValue.length - 1;
    for (; i >= 0 && newValue[i] != '1'; --i) {}
    var j = oldValue.length - 1;
    for (; j >= 0 && oldValue[j] != '1'; --j) {}
    if (i < j) j = i;
    var subNewValue = newValue.substring(j + 1);
    var subOldValue = oldValue.substring(j + 1);

    // get common prefix of subNewValue and subOldValue
    var common = 0;
    for (;
        common < subOldValue.length &&
            common < subNewValue.length &&
            subNewValue[common] == subOldValue[common];
        ++common) {}

    // get newStr from subNewValue
    var newStr = "";
    if (subNewValue.length > common) {
      newStr = subNewValue.substring(common);
    }

    // Set the value to the old value and early return if is still composing. (1 && 2)
    // 1. The composing range is valid
    // 2. The new string is shorter than the composing range.
    if (_textController.value.isComposingRangeValid) {
      final composingLength = _textController.value.composing.end -
          _textController.value.composing.start;
      if (composingLength > newStr.length) {
        _value = oldValue;
        return;
      }
    }

    // Delete the different part in the old value.
    for (i = 0; i < subOldValue.length - common; ++i) {
      inputModel.inputKey('VK_BACK');
    }

    // Input the new string.
    if (newStr.length > 1) {
      bind.sessionInputString(sessionId: sessionId, value: newStr);
    } else {
      inputChar(newStr);
    }
  }

  void _handleNonIOSSoftKeyboardInput(String newValue) {
    var oldValue = _value;
    _value = newValue;
    if (oldValue.isNotEmpty &&
        newValue.isNotEmpty &&
        oldValue[0] == '1' &&
        newValue[0] != '1') {
      // clipboard
      oldValue = '';
    }
    // This length-only diff assumes the IME appends at the end. If an IME
    // leaves the caret inside paired punctuation, later insertions can replay
    // the closing symbol: "()" -> "(a)" sends ")" instead of "a". This is a
    // client text-diff issue, independent of the host keyboard layout.
    if (newValue.length == oldValue.length) {
      // ?
    } else if (newValue.length < oldValue.length) {
      final char = 'VK_BACK';
      inputModel.inputKey(char);
    } else {
      final content = newValue.substring(oldValue.length);
      if (content.length > 1) {
        if (oldValue != '' &&
            content.length == 2 &&
            (content == '""' ||
                content == '()' ||
                content == '[]' ||
                content == '<>' ||
                content == "{}" ||
                content == '”“' ||
                content == '《》' ||
                content == '（）' ||
                content == '【】')) {
          // can not only input content[0], because when input ], [ are also auo insert, which cause ] never be input
          bind.sessionInputString(sessionId: sessionId, value: content);
          _openKeyboardUnlocked();
          return;
        }
        bind.sessionInputString(sessionId: sessionId, value: content);
      } else {
        inputChar(content);
      }
    }
  }

  // handle mobile virtual keyboard
  void handleSoftKeyboardInput(String newValue) {
    if (!inputModel.keyboardInputAllowed) {
      return;
    }
    if (isIOS) {
      _handleIOSSoftKeyboardInput(newValue);
    } else {
      _handleNonIOSSoftKeyboardInput(newValue);
    }
  }

  void inputChar(String char) {
    if (!inputModel.keyboardInputAllowed) {
      return;
    }
    if (char == '\n') {
      char = 'VK_RETURN';
    } else if (char == ' ') {
      char = 'VK_SPACE';
    }
    inputModel.inputKey(char);
  }

  bool _editingControls = false;
  void _onToolbarSettingsChanged() {
    if (mounted) _updateToolbar(() {});
  }

  Future<void> _sessionMenu() async {
    final action = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: Text(rdText('退出远程会话？')),
                actions: [
                  OverflowBar(
                      alignment: MainAxisAlignment.spaceBetween,
                      overflowAlignment: OverflowBarAlignment.end,
                      children: [
                        TextButton.icon(
                            onPressed: () => Navigator.pop(ctx, 'edit'),
                            icon: const Icon(Icons.dashboard_customize_outlined,
                                size: 16),
                            label: Text(rdText('布局设置')),
                            style: TextButton.styleFrom(
                                foregroundColor: Theme.of(ctx)
                                    .colorScheme
                                    .onSurfaceVariant)),
                        Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 6,
                            children: [
                              TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: Text(rdText('取消'))),
                              FilledButton(
                                  onPressed: () => Navigator.pop(ctx, 'exit'),
                                  child: Text(rdText('退出')))
                            ])
                      ])
                ]));
    if (!mounted) return;
    if (action == 'edit') await _editControls();
    if (action == 'exit') {
      if (allowAskForNoteAtEndOfConnection(gFFI, true)) {
        clientClose(sessionId, gFFI);
      } else {
        closeConnection();
      }
    }
  }

  bool _available(String command) {
    final peer = gFFI.ffiModel;
    final input = !isWebDesktop && !peer.viewOnly && peer.keyboard;
    if (ControlLayout.target(command) != null) return true;
    return switch (command) {
      'display' =>
        bind.mainGetBuildinOption(key: kOptionHideToolbarDisplaySettings) !=
            'Y',
      'controls' =>
        bind.mainGetBuildinOption(key: kOptionHideToolbarKeyboardSettings) !=
            'Y',
      'android' => input && peer.isPeerAndroid,
      'conversation' || 'chat' => !isWeb,
      'rotate' => isAndroid,
      'disconnect' || 'more' || 'pan' => true,
      'session:keyboard' || 'session:panel' || 'session:nextLayout' => input,
      _ => sessionActions.containsKey(command) || input && !peer.isPeerAndroid
    };
  }

  void _layoutAction(String action, BuildContext anchor) {
    if (!_available(action)) return;
    switch (action) {
      case 'disconnect':
        clientClose(sessionId, gFFI);
        break;
      case 'display':
        setState(() => _showEdit = false);
        showOptions(context, widget.id, gFFI.dialogManager);
        break;
      case 'controls':
        _editControls();
        break;
      case 'android':
        gFFI.dialogManager.toggleMobileActionsOverlay(ffi: gFFI);
        break;
      case 'rotate':
        applyRemoteOrientation(
            nextRemoteOrientation(MediaQuery.orientationOf(context)));
        break;
      case 'conversation':
        if (_voiceAvailable) {
          showChatOptions(widget.id, anchor);
        } else {
          onPressedTextChat(widget.id);
        }
        break;
      case 'more':
        setState(() => _showEdit = false);
        showActions(widget.id, anchor);
        break;
      case 'pan':
        _pad.togglePan();
        break;
    }
  }

  Future<void> _editControls([int? key]) => _withEditorInput(() async {
        if (key == null) {
          await showSessionControls(context, gFFI);
          if (mounted && !_pad.locked) {
            FocusManager.instance.primaryFocus?.unfocus();
            await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
            if (mounted) setState(() => _showEdit = false);
          }
        } else {
          await editControlKey(context, _pad, key);
        }
      });

  Future<void> _withEditorInput(Future<void> Function() open) async {
    if (_editingControls) return;
    _editingControls = true;
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
      await gFFI.invokeMethod('enable_soft_keyboard', true);
      if (mounted) await open();
    } finally {
      _editingControls = false;
      if (mounted && !_showEdit && !gFFI.chatModel.inputNode.hasFocus)
        await gFFI.invokeMethod('enable_soft_keyboard', false);
    }
  }

  void openKeyboard({bool panelOnly = false}) {
    if (!panelOnly && keyboardVisibilityController.isVisible && _showEdit) {
      _timer?.cancel();
      _mobileFocusNode.unfocus();
      _updateToolbar(() => _showEdit = false);
      return;
    }
    final allowWaylandKeyboard =
        mainGetPeerBoolOptionSync(widget.id, kPeerOptionAllowWaylandKeyboard);
    if (shouldShowWaylandKeyboardPrompt(
      connectionId: sessionId.toString(),
      isWaylandPeer: _shouldGateKeyboardForWayland(),
      allowWaylandKeyboardRemembered: allowWaylandKeyboard,
    )) {
      inputModel.keyboardInputAllowed = false;
      showWaylandKeyboardInputWarningDialog(
        id: widget.id,
        connectionId: sessionId.toString(),
        ffi: gFFI,
        onEnable: () async {
          _openKeyboardUnlocked(panelOnly: panelOnly);
        },
      );
      return;
    }
    _openKeyboardUnlocked(panelOnly: panelOnly);
  }

  void _openKeyboardUnlocked({bool forceIme = false, bool panelOnly = false}) {
    if (!_allowIme) return;
    inputModel.keyboardInputAllowed = true;
    if (panelOnly && _panelKey.currentState != null) {
      final state = _panelKey.currentState!;
      if (state.visible) {
        state.toggleCollapsed();
        return;
      }
      state.collapsed = false;
    }
    if (panelOnly || (!forceIme && _pad.keyboardMode == 'panel')) {
      _updateToolbar(() => _showGestureHelp = !_showGestureHelp);
      return;
    }
    _showGestureHelp = false;
    gFFI.invokeMethod("enable_soft_keyboard", true);
    // destroy first, so that our _value trick can work
    _value = initText;
    _textController.text = _value;
    _updateToolbar(() => _showEdit = false);
    _timer?.cancel();
    _timer = Timer(kMobileDelaySoftKeyboard, () {
      // show now, and sleep a while to requestFocus to
      // make sure edit ready, so that keyboard won't show/hide/show/hide happen
      if (!_allowIme) return;
      _updateToolbar(() => _showEdit = true);
      _timer?.cancel();
      _timer = Timer(kMobileDelaySoftKeyboardFocus, () {
        if (_allowIme && _showEdit && !gFFI.chatModel.inputNode.hasFocus)
          _mobileFocusNode.requestFocus();
      });
    });
  }

  // The session Overlay retains its initial entry across page rebuilds.
  void _updateToolbar(VoidCallback change) {
    if (!mounted) return;
    setState(change);
    _toolbarRevision.value++;
  }

  void _syncFloatingOverlay(Rect? rect, Size screen) {
    if (!SessionOverlayState.instance.updateToolbar(rect, screen)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) gFFI.canvasModel.updateSize();
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (popped, result) {
          if (!popped) _handleBack();
        },
        child: Scaffold(
          extendBody: false,
          body: Stack(
            children: [
              Positioned.fill(
                  child: Obx(
                () => Listener(
                    onPointerDown: (e) => _pointers.add(e.pointer),
                    onPointerUp: (e) => _pointers.remove(e.pointer),
                    onPointerCancel: (e) => _pointers.remove(e.pointer),
                    child: getRawPointerAndKeyBody(Overlay(
                      key: _blockableOverlayState.key,
                      initialEntries: [
                        OverlayEntry(builder: (context) {
                          return Container(
                            color: kColorCanvas,
                            child: isWebDesktop
                                ? getBodyForDesktopWithListener()
                                : SafeArea(
                                    child: OrientationBuilder(
                                        builder: (ctx, orientation) {
                                      orientation =
                                          MediaQuery.orientationOf(ctx);
                                      if (_currentOrientation != orientation) {
                                        _currentOrientation = orientation;
                                        _orientationTimer?.cancel();
                                        _orientationTimer = Timer(
                                            const Duration(milliseconds: 200),
                                            () {
                                          gFFI.dialogManager
                                              .resetMobileActionsOverlay(
                                                  ffi: gFFI);

                                          if (keyboardVisibilityController
                                              .isVisible) {
                                            gFFI.canvasModel
                                                .mobileFocusCanvasCursor();
                                          } else {
                                            gFFI.canvasModel.updateViewStyle();
                                          }
                                        });
                                      }
                                      return Container(
                                        color: MyTheme.canvasColor,
                                        child: CursorViewport(
                                            child: withKeyHelpTools()),
                                      );
                                    }),
                                  ),
                          );
                        })
                      ],
                    ))),
              )),
              Positioned.fill(
                  child: RecoveryOverlay(_recovery, closeConnection)),
            ],
          ),
        ));
  }

  bool _handleLocalKeyEvent(KeyEvent event) => handleMobileLocalKeyEvent(event,
      remoteFocused: _physicalFocusNode.hasPrimaryFocus,
      inputModel: inputModel);

  Widget getRawPointerAndKeyBody(Widget child) {
    final ffiModel = Provider.of<FfiModel>(context);
    return RawPointerMouseRegion(
      cursor: ffiModel.keyboard ? SystemMouseCursors.none : MouseCursor.defer,
      inputModel: inputModel,
      // Disable RawKeyFocusScope before the connecting is established.
      // The "Delete" key on the soft keyboard may be grabbed when inputting the password dialog.
      child: gFFI.ffiModel.pi.isSet.isTrue
          ? RawKeyFocusScope(
              localAndroidBack: isAndroid,
              focusNode: _physicalFocusNode,
              inputModel: inputModel,
              child: child)
          : child,
    );
  }

  bool get showCursorPaint =>
      !gFFI.ffiModel.isPeerAndroid &&
      !gFFI.canvasModel.cursorEmbedded &&
      !gFFI.inputModel.relativeMouseMode.value;

  // The key bar sits above the canvas, outside its gesture region: a touch on the bar must not
  // also reach the canvas recognizers, which would send it to the remote as a mouse event.
  // The cursor and the touch-mode virtual mouse stay above the bar, as they were inside the canvas
  // stack. The mouse-mode virtual mouse stays inside the region: see getBodyForMobile.
  Widget _inputControls(BuildContext context, EdgeInsets panel,
          Widget Function(EdgeInsets, Rect?, bool) buildPad) =>
      LayoutBuilder(builder: (context, constraints) {
        final media = MediaQueryData.fromView(View.of(context));
        final ime = media.viewInsets.bottom;
        final gap = _pad.inputGap;
        final edge = EdgeInsets.only(
            top: panel.top > 0 ? gap : 0,
            bottom: ime > 0 || panel.bottom > 0 ? gap : 0,
            left: panel.left > 0 ? gap : 0,
            right: panel.right > 0 ? gap : 0);
        final insets = panel + edge + EdgeInsets.only(bottom: ime);
        final obstacle = _pad.avoidInput
            ? _inputObstacle.value
                ?.shift(-Offset(panel.left + edge.left, panel.top + edge.top))
                .inflate(gap)
            : null;
        return Padding(
            padding: edge,
            child: buildPad(insets, obstacle, ime > 0 || _tuckToolbar));
      });

  Widget withKeyHelpTools() => Stack(children: [
        Positioned.fill(
            child: ValueListenableBuilder<int>(
                valueListenable: _toolbarRevision,
                builder: (_, revision, __) => _pad.panMode
                    ? GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onScaleUpdate: (d) {
                          final canvas = gFFI.canvasModel;
                          canvas.panX(d.focalPointDelta.dx);
                          canvas.panY(d.focalPointDelta.dy);
                          if (d.pointerCount > 1 && d.scale > 0) {
                            canvas.updateScale(
                                d.scale / _panScale, d.localFocalPoint);
                            _panScale = d.scale;
                          }
                        },
                        onScaleStart: (_) => _panScale = 1,
                        child: getBodyForMobile())
                    : !inputModel.isPhysicalMouse.value
                        ? RawTouchGestureDetectorRegion(
                            ffi: gFFI,
                            interruption: _inputEpoch,
                            metrics: gFFI.qualityMonitorModel.frames,
                            screenAction: (action) =>
                                _padState.currentState?.screenAction(action),
                            child: getBodyForMobile())
                        : getBodyForMobile())),
        ValueListenableBuilder<int>(
            valueListenable: _toolbarRevision,
            builder: (_, revision, child) => Obx(() {
                  final chatKeyboardRequested =
                      gFFI.chatModel.softKeyboardRequested.value;
                  return KeyHelpTools(
                      key: _panelKey,
                      onHeight: _panelChanged,
                      onIme: () => _openKeyboardUnlocked(forceIme: true),
                      keyboardIsVisible:
                          keyboardVisibilityController.isVisible &&
                              (_showEdit || chatKeyboardRequested),
                      showGestureHelp: _showGestureHelp);
                })),
        if (showCursorPaint) CursorPaint(widget.id),
        if (gFFI.ffiModel.touchMode)
          FloatingMouse(
            ffi: gFFI,
          ),
        Positioned.fill(
            child: ValueListenableBuilder<EdgeInsets>(
                valueListenable: _panelHeight,
                builder: (context, height, _) => Padding(
                    padding: height,
                    child: Stack(children: [
                      ListenableBuilder(
                          listenable: Listenable.merge(
                              [_toolbarRevision, _inputObstacle, _pad]),
                          builder: (ctx, _) => Consumer<FfiModel>(
                              builder: (ctx, peer, _) => _inputControls(
                                  ctx,
                                  height,
                                  (insets, obstacle, typing) => Obx(() =>
                                      FloatingControlPad(
                                          inputInsets: insets,
                                          inputObstacle: obstacle,
                                          key: _padState,
                                          ffi: gFFI,
                                          available: _available,
                                          onAction: _layoutAction,
                                          onEdit: _editControls,
                                          unread:
                                              gFFI.chatModel.remoteUnread.value,
                                          collapse: typing,
                                          toggle: _togglePanel,
                                          onBounds: (controls, rect) {
                                            final shift = Offset(
                                                insets.left - height.left,
                                                insets.top - height.top);
                                            if (shift != Offset.zero)
                                              controls = controls
                                                  .map((r) => r.shift(shift))
                                                  .toList();
                                            if (!listEquals(
                                                _controlBounds.value,
                                                controls)) {
                                              WidgetsBinding.instance
                                                  .addPostFrameCallback((_) {
                                                if (mounted)
                                                  _controlBounds.value =
                                                      controls;
                                              });
                                            }
                                            final media = MediaQuery.of(ctx);
                                            _syncFloatingOverlay(
                                                rect?.translate(
                                                    media.padding.left +
                                                        insets.left,
                                                    media.padding.top +
                                                        insets.top),
                                                media.size);
                                          }))))),
                      ListenableBuilder(
                          listenable: _pad,
                          builder: (context, _) => _pad.panMode
                              ? Align(
                                  alignment: Alignment.topCenter,
                                  child: FilledButton.icon(
                                      onPressed: _pad.togglePan,
                                      icon: const Icon(Icons.pan_tool_outlined),
                                      label: Text(rdText('结束移动画面'))))
                              : const SizedBox.shrink()),
                      ListenableBuilder(
                          listenable: _pad,
                          builder: (context, _) => !_pad.locked
                              ? _EditBar(
                                  withInput: _withEditorInput,
                                  pad: _pad,
                                  controls: _controlBounds,
                                  edit: () => _editControls())
                              : const SizedBox.shrink()),
                      Positioned.fill(
                          child: ValueListenableBuilder<List<Rect>>(
                              valueListenable: _controlBounds,
                              builder: (_, controls, __) => QualityFloat(
                                  gFFI.qualityMonitorModel,
                                  controls: controls))),
                    ])))),
      ]);

  Widget getBodyForMobile() {
    return Container(
        color: MyTheme.canvasColor,
        child: Stack(children: () {
          final paints = [
            ImagePaint(ffiModel: gFFI.ffiModel),
            SizedBox(
              width: 0,
              height: 0,
              child: !_showEdit
                  ? Container()
                  : TextFormField(
                      textInputAction: TextInputAction.newline,
                      autocorrect: false,
                      // Flutter 3.16.9 Android.
                      // `enableSuggestions` causes secure keyboard to be shown.
                      // https://github.com/flutter/flutter/issues/139143
                      // https://github.com/flutter/flutter/issues/146540
                      // enableSuggestions: false,
                      autofocus: false,
                      focusNode: _mobileFocusNode,
                      maxLines: null,
                      controller: _textController,
                      // trick way to make backspace work always
                      keyboardType: TextInputType.multiline,
                      // `onChanged` may be called depending on the input method if this widget is wrapped in
                      // `Focus(onKeyEvent: ..., child: ...)`
                      // For `Backspace` button in the soft keyboard:
                      // en/fr input method:
                      //      1. The button will not trigger `onKeyEvent` if the text field is not empty.
                      //      2. The button will trigger `onKeyEvent` if the text field is empty.
                      // ko/zh/ja input method: the button will trigger `onKeyEvent`
                      //                     and the event will not popup if `KeyEventResult.handled` is returned.
                      onChanged: handleSoftKeyboardInput,
                    ).workaroundFreezeLinuxMint(),
            ),
          ];
          // Holding a virtual button while another finger drags needs both pointers in the canvas
          // recognizers (isSpecialHoldDragActive), so these stay inside the gesture region.
          if (!gFFI.ffiModel.touchMode) {
            paints.add(FloatingMouseWidgets(
              ffi: gFFI,
            ));
          }
          return paints;
        }()));
  }

  Widget getBodyForDesktopWithListener() {
    final ffiModel = Provider.of<FfiModel>(context);
    var paints = <Widget>[ImagePaint(ffiModel: ffiModel)];
    if (showCursorPaint) {
      final cursor = bind.sessionGetToggleOptionSync(
          sessionId: sessionId, arg: 'show-remote-cursor');
      if (ffiModel.keyboard || cursor) {
        paints.add(CursorPaint(widget.id));
      }
    }
    return Container(
        color: MyTheme.canvasColor, child: Stack(children: paints));
  }

  List<TTextMenu> _getMobileActionMenus() {
    if (gFFI.ffiModel.pi.platform != kPeerPlatformAndroid ||
        !gFFI.ffiModel.keyboard) {
      return [];
    }
    final enabled = versionCmp(gFFI.ffiModel.pi.version, '1.2.7') >= 0;
    if (!enabled) return [];
    return [
      TTextMenu(
        child: Text(translate('Back')),
        onPressed: () => gFFI.inputModel.onMobileBack(),
      ),
      TTextMenu(
        child: Text(translate('Home')),
        onPressed: () => gFFI.inputModel.onMobileHome(),
      ),
      TTextMenu(
        child: Text(translate('Apps')),
        onPressed: () => gFFI.inputModel.onMobileApps(),
      ),
      TTextMenu(
        child: Text(translate('Volume up')),
        onPressed: () => gFFI.inputModel.onMobileVolumeUp(),
      ),
      TTextMenu(
        child: Text(translate('Volume down')),
        onPressed: () => gFFI.inputModel.onMobileVolumeDown(),
      ),
      TTextMenu(
        child: Text(translate('Power')),
        onPressed: () => gFFI.inputModel.onMobilePower(),
      ),
    ];
  }

  void _connectionInfo() {
    final monitor = gFFI.qualityMonitorModel;
    rdSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
            top: false,
            child: ListenableBuilder(
                listenable: Listenable.merge([monitor, gFFI.ffiModel]),
                builder: (context, _) {
                  final data = monitor.data;
                  final peer = gFFI.ffiModel;
                  final rect = peer.rect;
                  return ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text(rdText('连接信息'),
                                  style: RdStyle.panelTitle)),
                          CloseButton()
                        ]),
                        for (final row in [
                          (
                            '连接方式',
                            peer.direct == null
                                ? null
                                : peer.direct!
                                    ? rdText('直连')
                                    : rdText('中继')
                          ),
                          ('传输协议', peer.cachedPeerData.streamType),
                          (
                            '延迟',
                            data.delay == null ? null : '${data.delay} ms'
                          ),
                          ('帧率', data.fps),
                          (
                            '画面分辨率',
                            rect == null
                                ? null
                                : '${rect.width.round()} × ${rect.height.round()}'
                          ),
                          ('编码', data.codecFormat),
                          ('接收速率', data.speed)
                        ])
                          Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: Row(children: [
                                Text(rdText(row.$1)),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Text(
                                        row.$2?.isNotEmpty == true
                                            ? row.$2!
                                            : '—',
                                        textAlign: TextAlign.end))
                              ])),
                        if (monitor.show) QualityHistory(monitor.frames)
                      ]);
                })));
  }

  void showActions(String id, BuildContext anchor) async {
    final mobileActionMenus = [
      TTextMenu(child: Text(rdText('连接信息')), onPressed: _connectionInfo),
      ..._getMobileActionMenus()
    ];
    final menus = toolbarControls(context, id, gFFI);

    final List<PopupMenuEntry<int>> more = [
      ...mobileActionMenus
          .asMap()
          .entries
          .map((e) => PopupMenuItem<int>(
              height: RdStyle.menuHeight,
              padding: RdStyle.menuPadding,
              child: e.value.getChild(),
              value: e.key))
          .toList(),
      if (mobileActionMenus.isNotEmpty) const PopupMenuDivider(height: 9),
      ...menus
          .asMap()
          .entries
          .map((e) => PopupMenuItem<int>(
              height: RdStyle.menuHeight,
              padding: RdStyle.menuPadding,
              child: e.value.getChild(),
              value: e.key + mobileActionMenus.length))
          .toList(),
    ];
    () async {
      var index = await showMenu(
        popUpAnimationStyle: rdEffects.animation,
        shape: RdMenu.shape(context),
        surfaceTintColor: Colors.transparent,
        constraints: RdMenu.bounds,
        context: context,
        position: _menuPosition(anchor, more.length),
        items: more,
        elevation: 4,
      );
      if (index != null) {
        if (index < mobileActionMenus.length) {
          mobileActionMenus[index].onPressed?.call();
        } else if (index < mobileActionMenus.length + menus.length) {
          menus[index - mobileActionMenus.length].onPressed?.call();
        }
      }
    }();
  }

  void _registerMobileChatShortcut() {
    if (!isMobile) return;
    gFFI.shortcutModel.register(kShortcutActionToggleChat,
        () => onPressedTextChat(widget.id, requestSoftKeyboard: false));
  }

  onPressedTextChat(String id, {bool requestSoftKeyboard = true}) {
    if (gFFI.chatModel.chatWindowOverlayEntry == null) {
      setState(() => _showEdit = false);
    }
    gFFI.chatModel.changeCurrentKey(MessageKey(id, ChatModel.clientModeID));
    gFFI.chatModel.toggleChatOverlay(requestSoftKeyboard: requestSoftKeyboard);
  }

  showChatOptions(String id, BuildContext anchor) async {
    onPressVoiceCall() => bind.sessionRequestVoiceCall(sessionId: sessionId);
    onPressEndVoiceCall() => bind.sessionCloseVoiceCall(sessionId: sessionId);

    makeTextMenu(String label, Widget icon, VoidCallback onPressed,
            {TextStyle? labelStyle}) =>
        TTextMenu(
          child: Text(translate(label), style: labelStyle),
          trailingIcon: Transform.scale(
            scale: (isDesktop || isWebDesktop) ? 0.8 : 1,
            child: IgnorePointer(
              child: IconButton(
                onPressed: null,
                icon: icon,
              ),
            ),
          ),
          onPressed: onPressed,
        );

    final isInVoice = [
      VoiceCallStatus.waitingForResponse,
      VoiceCallStatus.connected
    ].contains(gFFI.chatModel.voiceCallStatus.value);
    if (!isInVoice &&
        bind.mainGetBuildinOption(key: kOptionHideToolbarVoiceCall) == 'Y') {
      onPressedTextChat(id);
      return;
    }
    final menus = [
      makeTextMenu(
          'Text chat',
          Icon(Icons.message, color: Theme.of(context).colorScheme.primary),
          () => onPressedTextChat(widget.id)),
      isInVoice
          ? makeTextMenu(
              'End voice call',
              SvgPicture.asset(
                'assets/call_wait.svg',
                colorFilter:
                    ColorFilter.mode(Colors.redAccent, BlendMode.srcIn),
              ),
              onPressEndVoiceCall,
              labelStyle: TextStyle(color: Colors.redAccent))
          : makeTextMenu(
              'Voice call',
              SvgPicture.asset(
                'assets/call_wait.svg',
                colorFilter: ColorFilter.mode(
                    Theme.of(context).colorScheme.primary, BlendMode.srcIn),
              ),
              onPressVoiceCall),
    ];

    final menuItems = menus
        .asMap()
        .entries
        .map((e) => PopupMenuItem<int>(
            height: RdStyle.menuHeight,
            padding: RdStyle.menuPadding,
            child: e.value.getChild(),
            value: e.key))
        .toList();
    Future.delayed(Duration.zero, () async {
      if (!mounted || !anchor.mounted) return;
      var index = await showMenu(
        popUpAnimationStyle: rdEffects.animation,
        shape: RdMenu.shape(context),
        surfaceTintColor: Colors.transparent,
        constraints: RdMenu.bounds,
        context: context,
        position: _menuPosition(anchor, menuItems.length),
        items: menuItems,
        elevation: 4,
      );
      if (index != null && index < menus.length) {
        menus[index].onPressed?.call();
      }
    });
  }

  /// aka changeTouchMode
  BottomAppBar getGestureHelp() {
    return BottomAppBar(
        child: SingleChildScrollView(
            controller: ScrollController(),
            padding: EdgeInsets.symmetric(vertical: 10),
            child: GestureHelp(
              touchMode: gFFI.ffiModel.touchMode,
              onTouchModeChange: (t) {
                gFFI.ffiModel.toggleTouchMode();
                final v = gFFI.ffiModel.touchMode ? 'Y' : 'N';
                bind.mainSetLocalOption(key: kOptionTouchMode, value: v);
              },
              virtualMouseMode: gFFI.ffiModel.virtualMouseMode,
              inputModel: gFFI.inputModel,
            )));
  }

  // * Currently mobile does not enable map mode
  // void changePhysicalKeyboardInputMode() async {
  //   var current = await bind.sessionGetKeyboardMode(id: widget.id) ?? "legacy";
  //   gFFI.dialogManager.show((setState, close) {
  //     void setMode(String? v) async {
  //       await bind.sessionSetKeyboardMode(id: widget.id, value: v ?? "");
  //       setState(() => current = v ?? '');
  //       Future.delayed(Duration(milliseconds: 300), close);
  //     }
  //
  //     return CustomAlertDialog(
  //         title: Text(translate('Physical Keyboard Input Mode')),
  //         content: Column(mainAxisSize: MainAxisSize.min, children: [
  //           getRadio('Legacy mode', 'legacy', current, setMode),
  //           getRadio('Map mode', 'map', current, setMode),
  //         ]));
  //   }, clickMaskDismiss: true);
  // }
}

class KeyHelpTools extends StatefulWidget {
  const KeyHelpTools(
      {super.key,
      required this.keyboardIsVisible,
      required this.showGestureHelp,
      required this.onHeight,
      required this.onIme});
  final bool keyboardIsVisible, showGestureHelp;
  final void Function(EdgeInsets, Rect?) onHeight;
  final VoidCallback onIme;
  @override
  State<KeyHelpTools> createState() => _KeyHelpToolsState();
}

class _KeyHelpToolsState extends State<KeyHelpTools>
    with WidgetsBindingObserver {
  final pad = ControlPadSettings.instance;
  final anchor = GlobalKey();
  final layoutButton = GlobalKey();
  final timers = <int, Timer>{};
  final held = <int, String>{};
  final starts = <int, Offset>{};
  final repeated = <int>{};
  final once = <String>{};
  final locked = <String>{};
  final last = <String, DateTime>{};
  bool collapsed = false, pinned = false;
  void toggleCollapsed() => setState(() => collapsed = !collapsed);
  Offset position = const Offset(12, 12);
  InputModel get input => gFFI.inputModel;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    release();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      release();
      if (mounted) setState(() {});
    }
  }

  @override
  void didUpdateWidget(KeyHelpTools old) {
    super.didUpdateWidget(old);
    if (!visible) release();
  }

  bool get visible =>
      pinned ||
      widget.showGestureHelp ||
      (widget.keyboardIsVisible && pad.keyboardMode != 'ime');
  void modifier(String key, bool value) {
    switch (key) {
      case 'Ctrl':
        input.ctrl = value;
        break;
      case 'Alt':
        input.alt = value;
        break;
      case 'Shift':
        input.shift = value;
        break;
      case 'Win':
        input.command = value;
        break;
    }
  }

  void release() {
    for (final t in timers.values) {
      t.cancel();
    }
    timers.clear();
    for (final p in held.keys.toList()) {
      up(p, true);
    }
    for (final k in {...once, ...locked}) {
      modifier(k, false);
    }
    once.clear();
    locked.clear();
    last.clear();
  }

  void up(int id, bool cancelled) {
    starts.remove(id);
    repeated.remove(id);
    final timer = timers.remove(id);
    final short = timer?.isActive ?? false;
    timer?.cancel();
    final key = held.remove(id);
    if (key == null) return;
    if (panelModifiers.contains(key)) {
      if (short && !cancelled) {
        final now = DateTime.now();
        if (locked.remove(key)) {
          once.remove(key);
        } else if (now.difference(last[key] ?? DateTime(2000)).inMilliseconds <
            350) {
          locked.add(key);
          once.remove(key);
        } else {
          once.add(key);
        }
        last[key] = now;
      }
      modifier(key, once.contains(key) || locked.contains(key));
    } else if (['left', 'right', 'middle'].contains(key)) {
      input.releasePadButton(mouse(key));
      padMouseHeld[input] =
          held.values.any((v) => ['left', 'right', 'middle'].contains(v));
    }
  }

  MouseButtons mouse(String k) => k == 'left'
      ? MouseButtons.left
      : k == 'right'
          ? MouseButtons.right
          : MouseButtons.wheel;
  Future<void> editLayout() async {
    final focus = FocusManager.instance.primaryFocus;
    final restore = widget.keyboardIsVisible;
    await showKeyboardEditor(context, pad);
    if (!mounted ||
        !restore ||
        !widget.keyboardIsVisible ||
        focus?.context == null) return;
    focus!.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.keyboardIsVisible && focus.hasFocus)
        SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    });
  }

  void action(String key, Map data, String slot) {
    switch (key) {
      case '切换布局':
        data[slot] = (data[slot] + 1) % data['profiles'].length;
        pad.saveLayouts(Map<String, dynamic>.from(data));
        showToast(data['profiles'][data[slot]]['name'],
            timeout: const Duration(milliseconds: 1000));
        break;
      case '设置':
        editLayout();
        break;
      case '固定':
        pinned = !pinned;
        break;
      case '收起':
        collapsed = true;
        break;
      case '输入法':
        widget.onIme();
        break;
      case 'doubleClick':
        input.tap(MouseButtons.left);
        input.tap(MouseButtons.left);
        break;
      case 'scrollUp':
      case 'scrollDown':
        input.scroll(key == 'scrollUp' ? 1 : -1);
        break;
      case 'scrollLeft':
      case 'scrollRight':
        input.scroll(0, x: key == 'scrollLeft' ? -1 : 1);
        break;
      default:
        final sessionAction = sessionActions[key];
        if (sessionAction != null) {
          gFFI.shortcutModel.onTriggered(sessionAction.id);
        } else {
          input.sendPadKey(key);
        }
    }
    for (final k in once) {
      if (!held.containsValue(k)) modifier(k, false);
    }
    once.clear();
  }

  Widget button(Map item, Map data, String slot, double size) {
    final String key = item['key'];
    final active = held.containsValue(key) ||
        once.contains(key) ||
        locked.contains(key) ||
        (key == '固定' && pinned);
    if (key == '空白' || key == '分隔线')
      return SizedBox(
          width: size * item['width'],
          height: size,
          child: key == '空白'
              ? null
              : const VerticalDivider(color: Colors.white38));
    return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          final id = e.pointer;
          starts[id] = e.position;
          held[id] = key;
          if (panelModifiers.contains(key)) {
            modifier(key, true);
            timers[id] = Timer(const Duration(milliseconds: 320), () {});
          } else if (['left', 'middle', 'right'].contains(key)) {
            padMouseHeld[input] = true;
            input.sendMouse('down', mouse(key));
          } else {
            if (item['repeat'] == true &&
                ControlPadSettings.validCommand(key) &&
                !sessionActions.containsKey(key)) {
              timers[id] = Timer(ControlPadSettings.instance.holdDelay, () {
                repeated.add(id);
                action(key, data, slot);
                timers[id] = Timer.periodic(const Duration(milliseconds: 65),
                    (_) => action(key, data, slot));
              });
            }
          }
          setState(() {});
        },
        onPointerMove: (e) {
          final origin = starts[e.pointer];
          if (origin != null &&
              (e.position - origin).distance > 10 &&
              !['left', 'middle', 'right'].contains(key))
            setState(() => up(e.pointer, true));
        },
        onPointerUp: (e) {
          if (held.containsKey(e.pointer) &&
              !repeated.contains(e.pointer) &&
              !panelModifiers.contains(key) &&
              !['left', 'middle', 'right'].contains(key))
            action(key, data, slot);
          if (mounted) setState(() => up(e.pointer, false));
        },
        onPointerCancel: (e) => setState(() => up(e.pointer, true)),
        child: PanelKeyFace(item,
            size: size, active: active, locked: locked.contains(key)));
  }

  @override
  Widget build(BuildContext context) {
    final data = panelData(pad);
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    final slot = panelSlot(data, wide);
    final Map profile = data['profiles'][data[slot]];
    final dock = profile['dock'];
    final side = dock == 'left' || dock == 'right';
    final floating = dock == 'float';
    final double size = profile['size'], gap = profile['gap'];
    final rows = [
      for (final List row in profile['rows'])
        row
            .where((k) => !const ['固定', '切换布局', '设置', '收起'].contains(k['key']))
            .toList()
    ];
    return Positioned.fill(child: LayoutBuilder(builder: (context, c) {
      final bounds = c.biggest;
      final width = side
          ? size + 8
          : floating
              ? bounds.width * 0.74
              : bounds.width;
      final height = side
          ? bounds.height
          : (bounds.height * 0.44)
              .clamp(0.0, (size + gap) * (wide ? 1 : 3) + 8);
      final pos = Offset(position.dx.clamp(0.0, bounds.width - width),
          position.dy.clamp(0.0, bounds.height - height));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final box = anchor.currentContext?.findRenderObject() as RenderBox?;
        final rect =
            box == null ? null : box.localToGlobal(Offset.zero) & box.size;
        final h = rect?.height ?? 0;
        final w = rect?.width ?? 0;
        final insets = EdgeInsets.only(
            top: dock == 'top' ? h : 0,
            bottom: dock == 'bottom' ? h : 0,
            left: dock == 'left' ? w : 0,
            right: dock == 'right' ? w : 0);
        widget.onHeight(
            insets,
            floating && visible && rect != null
                ? rect.shift(-((context.findRenderObject() as RenderBox)
                    .localToGlobal(Offset.zero)))
                : null);
        final canvas = gFFI.canvasModel;
        final obstacle =
            (side || (floating && pad.overlayBehavior == 'avoid')) &&
                    rect != null
                ? rect.shift(-((context.findRenderObject() as RenderBox)
                    .localToGlobal(Offset.zero)))
                : null;
        final measured = Size(bounds.width,
            (bounds.height - insets.vertical).clamp(0.0, bounds.height));
        final changed = canvas.mobileViewport != measured ||
            canvas.panelBottom != insets.bottom ||
            canvas.floatingPanel != obstacle;
        canvas.mobileViewport = measured;
        canvas.panelBottom = insets.bottom;
        canvas.floatingPanel = obstacle;
        gFFI.cursorModel.keyHelpToolsVisibilityChanged(
            dock == 'top' ? rect : null, widget.keyboardIsVisible);
        if (changed) canvas.mobileFocusCanvasCursor();
      });
      if (!visible) return const SizedBox.shrink();
      final axis = side ? Axis.vertical : Axis.horizontal;
      Widget tool(IconData icon, String label, VoidCallback tap,
              {bool active = false, VoidCallback? hold}) =>
          ControlHold(
              delay: ControlPadSettings.instance.holdDelay,
              key: hold == null ? null : layoutButton,
              onLongPress: hold,
              child: IconButton(
                  tooltip: hold == null ? label : null,
                  padding: EdgeInsets.zero,
                  constraints: BoxConstraints.tightFor(width: 32, height: 32),
                  icon: Icon(icon,
                      size: 17,
                      color: active ? const Color(0xffa8daff) : Colors.white),
                  onPressed: tap));
      final tools = [
        if (collapsed)
          tool(Icons.keyboard_outlined, '展开扩展键盘',
              () => setState(() => collapsed = false))
        else ...[
          tool(pinned ? Icons.push_pin : Icons.push_pin_outlined, '固定',
              () => setState(() => pinned = !pinned),
              active: pinned),
          tool(Icons.swap_horiz, '切换布局', () => action('切换布局', data, slot),
              hold: () async {
            final List profiles = data['profiles'];
            final choice = await rdAnchoredChoice(
                layoutButton.currentContext!,
                {
                  for (int i = 0; i < profiles.length; i++)
                    i.toString(): profiles[i]['name']
                },
                selected: data[slot].toString());
            if (choice != null && mounted) {
              data[slot] = int.parse(choice);
              await pad.saveLayouts(data);
            }
          }),
          tool(Icons.tune, '设置', () => editLayout()),
          tool(Icons.expand_more, '收起', () => setState(() => collapsed = true)),
          if (floating)
            GestureDetector(
                onPanUpdate: (e) => setState(() => position = pos + e.delta),
                child: const Icon(Icons.drag_indicator, color: Colors.white))
        ]
      ];
      Widget line(List items, bool first) =>
          LayoutBuilder(builder: (ctx, limits) {
            final available = side ? limits.maxHeight : limits.maxWidth;
            final extent = (tools.length * 32.0)
                .clamp(0.0, collapsed ? available : available * 0.55);
            return Flex(direction: axis, children: [
              if (first)
                SizedBox(
                    width: side ? null : extent,
                    height: side ? extent : null,
                    child: SingleChildScrollView(
                        scrollDirection: axis,
                        child: Flex(
                            mainAxisSize: MainAxisSize.min,
                            direction: axis,
                            children: tools))),
              Expanded(
                  child: SingleChildScrollView(
                      scrollDirection: axis,
                      child: Flex(
                          mainAxisSize: MainAxisSize.min,
                          direction: axis,
                          children: [
                            for (final item in items)
                              Padding(
                                  padding: EdgeInsets.only(
                                      right: side ? 0 : gap,
                                      bottom: side ? gap : 0),
                                  child: button(item, data, slot, size))
                          ])))
            ]);
          });
      final panelRadius =
          collapsed || floating ? RdStyle.controlRadius : BorderRadius.zero;
      final panel = Container(
          key: anchor,
          decoration: BoxDecoration(
              color: RdStyle.overlaySurface.withOpacity(profile['opacity']),
              borderRadius: panelRadius),
          foregroundDecoration: rdEffects.frame('keyboard')
              ? BoxDecoration(
                  borderRadius: panelRadius,
                  border: Border.all(color: Colors.white24, width: 0))
              : null,
          width: collapsed ? 40 : width,
          height: collapsed ? 36 : null,
          constraints: BoxConstraints(maxHeight: height),
          padding: EdgeInsets.all(collapsed ? 2 : 4),
          child: collapsed
              ? tools.first
              : side || wide || rows.isEmpty
                  ? line(
                      collapsed ? [] : rows.expand((r) => r as List).toList(),
                      true)
                  : SingleChildScrollView(
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                          for (var i = 0; i < rows.length; i++)
                            Padding(
                                padding: EdgeInsets.only(
                                    bottom: i == rows.length - 1 ? 0 : gap),
                                child: line(rows[i], i == 0))
                        ])));
      return Stack(children: [
        Positioned(
            left: floating
                ? pos.dx
                : dock == 'right'
                    ? null
                    : 0,
            right: dock == 'right' ? 0 : null,
            top: floating
                ? pos.dy
                : dock == 'bottom'
                    ? null
                    : 0,
            bottom: dock == 'bottom' ? 0 : null,
            child: floating && pad.overlayBehavior == 'fade' && pad.locked
                ? CursorFade(
                    radius: pad.fadeRadius,
                    opacity: pad.fadeOpacity,
                    changes:
                        Listenable.merge([gFFI.cursorModel, gFFI.canvasModel]),
                    position: () {
                      final canvas = gFFI.canvasModel;
                      return (context.findRenderObject() as RenderBox)
                          .localToGlobal(gFFI.cursorModel
                              .getCursorViewportPosition(
                                  canvas.x, canvas.y + canvas.getAdjustY()));
                    },
                    child: panel)
                : panel)
      ]);
    }));
  }
}

class ImagePaint extends StatelessWidget {
  final FfiModel ffiModel;
  ImagePaint({Key? key, required this.ffiModel}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final m = Provider.of<ImageModel>(context);
    final c = Provider.of<CanvasModel>(context);
    var s = c.scale;
    if (ffiModel.isPeerLinux) {
      final displays = ffiModel.pi.getCurDisplays();
      if (displays.isNotEmpty) {
        s = s / displays[0].scale;
      }
    }
    final adjust = c.getAdjustY();
    // Keep the video layer independent of cursor and control repaints.
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        willChange: true,
        painter: ImagePainter(
            onPaint: isAndroid
                ? m.parent.target?.qualityMonitorModel.frames.painted
                : null,
            image: m.image,
            x: c.x / s,
            y: (c.y + adjust) / s,
            scale: s),
      ),
    );
  }
}

class CursorPaint extends StatelessWidget {
  late final String id;
  CursorPaint(this.id);

  @override
  Widget build(BuildContext context) {
    final m = Provider.of<CursorModel>(context);
    final c = Provider.of<CanvasModel>(context);
    final ffiModel = Provider.of<FfiModel>(context);
    final s = c.scale;
    double hotx = m.hotx;
    double hoty = m.hoty;
    var image = m.image;
    if (image == null) {
      if (preDefaultCursor.image != null) {
        image = preDefaultCursor.image;
        hotx = preDefaultCursor.image!.width / 2;
        hoty = preDefaultCursor.image!.height / 2;
      }
    }
    if (preForbiddenCursor.image != null &&
        !ffiModel.viewOnly &&
        !ffiModel.keyboard &&
        !ShowRemoteCursorState.find(id).value) {
      image = preForbiddenCursor.image;
      hotx = preForbiddenCursor.image!.width / 2;
      hoty = preForbiddenCursor.image!.height / 2;
    }
    if (image == null) {
      return Offstage();
    }

    final minSize = 12.0;
    double mins =
        minSize / (image.width > image.height ? image.width : image.height);
    double factor = 1.0;
    if (s < mins) {
      factor = s / mins;
    }
    final s2 = s < mins ? mins : s;
    final adjust = c.getAdjustY();
    return CustomPaint(
      painter: ImagePainter(
          image: image,
          x: (m.x - hotx) * factor + c.x / s2,
          y: (m.y - hoty) * factor + (c.y + adjust) / s2,
          scale: s2),
    );
  }
}

void showOptions(
    BuildContext context, String id, OverlayDialogManager dialogManager) async {
  late VoidCallback closeDisplay;
  var displays = <Widget>[];
  final pi = gFFI.ffiModel.pi;

  final privacyModeState = PrivacyModeState.find(id);
  if (pi.displays.length > 1 &&
      pi.currentDisplay != kAllDisplayValue &&
      (privacyModeState.isEmpty ||
          allowDisplaySwitchInPrivacyMode(pi, privacyModeState.value))) {
    displays.add(RdSegments(
        options: [for (var i = 1; i <= pi.displays.length; i++) '屏幕 $i'],
        index: pi.currentDisplay,
        select: (i) {
          if (i == pi.currentDisplay) return;
          openMonitorInTheSameTab(i, gFFI, pi);
          closeDisplay();
        }));
  }
  List<TRadioMenu<String>> viewStyleRadios =
      await toolbarViewStyle(context, id, gFFI);
  List<TRadioMenu<String>> imageQualityRadios =
      await toolbarImageQuality(context, id, gFFI);
  List<TRadioMenu<String>> codecRadios = await toolbarCodec(context, id, gFFI);
  List<TToggleMenu> cursorToggles = await toolbarCursor(context, id, gFFI);
  List<TToggleMenu> displayToggles =
      await toolbarDisplayToggle(context, id, gFFI);
  if (isMobile) {
    displayToggles.insert(
        0,
        TToggleMenu(
            child: Text(translate('Lock canvas')),
            value: gFFI.canvasModel.locked,
            onChanged: (value) => gFFI.canvasModel.setLocked(value == true)));
  }

  List<TToggleMenu> privacyModeList = [];
  if ((gFFI.ffiModel.pi.features.privacyMode && gFFI.ffiModel.keyboard) ||
      privacyModeState.isNotEmpty) {
    privacyModeList = toolbarPrivacyMode(privacyModeState, context, id, gFFI);
    if (privacyModeList.length == 1) {
      displayToggles.add(privacyModeList[0]);
    }
  }

  if (!context.mounted) return;
  await rdDisplaySheet(context, (close, open, back) {
    closeDisplay = close;
    final resolution = getResolutionMenu(gFFI, id, open, back, close);
    final virtual = getVirtualDisplayMenu(gFFI, id, open, back, close);
    final links = [
      for (final menu in [resolution, virtual])
        if (menu != null)
          ListTile(
              title: menu.child,
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () {
                menu.onPressed?.call();
              }),
      if (privacyModeList.length > 1)
        ListTile(
            title: Text(translate('Privacy mode')),
            trailing: const Icon(Icons.chevron_right, size: 18),
            onTap: () => open(RdSheetPage(
                title: translate('Privacy mode'),
                onBack: back,
                close: close,
                children: [RdDisplayToggles('', privacyModeList)])))
    ];
    return RdSheetPage(
        title: '画面设置',
        status: gFFI.ffiModel.getConnectionImageText(compact: true),
        close: () => close(),
        children: [
          if (displays.isNotEmpty)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: displays.single),
          if (viewStyleRadios.isNotEmpty)
            RdDisplayGroup('缩放模式', viewStyleRadios,
                extra: (mode) => mode == kRemoteViewStyleCustom
                    ? MobileCustomScaleControls(ffi: gFFI)
                    : const SizedBox.shrink()),
          if (imageQualityRadios.isNotEmpty)
            RdDisplayGroup('图像质量', imageQualityRadios),
          if (codecRadios.isNotEmpty)
            RdDisplayGroup('视频编码', codecRadios,
                choiceLabels: isAndroid && gFFI.ffiModel.direct == true
                    ? const {'h264': 'H.264 · 流畅优先', 'h265': 'H.265 · 节省带宽'}
                    : const {}),
          if (links.isNotEmpty) RdSection('显示管理', links),
          if (cursorToggles.isNotEmpty)
            RdDisplayToggles('鼠标与指针', cursorToggles),
          if (displayToggles.isNotEmpty)
            RdDisplayToggles('显示选项', displayToggles),
        ]);
  }).whenComplete(() {
    _disableAndroidSoftKeyboard();
  });
}

TTextMenu? getVirtualDisplayMenu(FFI ffi, String id, ValueChanged<Widget> open,
    VoidCallback back, VoidCallback closeParent) {
  if (!showVirtualDisplayMenu(ffi)) {
    return null;
  }
  return TTextMenu(
    child: Text(translate("Virtual display")),
    onPressed: () {
      final children = getVirtualDisplayMenuChildren(ffi, id, back);
      open(RdSheetPage(
          title: translate('Virtual display'),
          onBack: back,
          close: closeParent,
          children: [RdSection('', children)]));
    },
  );
}

TTextMenu? getResolutionMenu(FFI ffi, String id, ValueChanged<Widget> open,
    VoidCallback back, VoidCallback closeParent) {
  final ffiModel = ffi.ffiModel;
  final pi = ffiModel.pi;
  final resolutions = pi.resolutions;
  final display = pi.tryGetDisplayIfNotAllDisplay(display: pi.currentDisplay);

  final visible =
      ffiModel.keyboard && (resolutions.length > 1) && display != null;
  if (!visible) return null;

  return TTextMenu(
    child: Text(translate("Resolution")),
    onPressed: () {
      final children = resolutions
          .map((e) => RdChoice<String>(
                Text('${e.width}x${e.height}'),
                '${e.width}x${e.height}',
                '${display.width}x${display.height}',
                (value) {
                  back();
                  bind.sessionChangeResolution(
                    sessionId: ffi.sessionId,
                    display: pi.currentDisplay,
                    width: e.width,
                    height: e.height,
                  );
                },
              ))
          .toList();
      open(RdSheetPage(
          title: translate('Resolution'),
          onBack: back,
          close: closeParent,
          children: [RdSection('', children)]));
    },
  );
}

class FABLocation extends FloatingActionButtonLocation {
  FloatingActionButtonLocation location;
  double offsetX;
  double offsetY;
  FABLocation(this.location, this.offsetX, this.offsetY);

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final offset = location.getOffset(scaffoldGeometry);
    return Offset(offset.dx + offsetX, offset.dy + offsetY);
  }
}

class _EditBar extends StatefulWidget {
  const _EditBar(
      {required this.pad,
      required this.controls,
      required this.edit,
      required this.withInput});
  final Future<void> Function(Future<void> Function()) withInput;
  final ControlPadSettings pad;
  final ValueNotifier<List<Rect>> controls;
  final VoidCallback edit;
  @override
  State<_EditBar> createState() => _EditBarState();
}

class _EditBarState extends State<_EditBar> {
  Offset? position;
  bool folded = false, dragging = false;
  Size? viewport;
  Object? lastSaved;
  ControlPadSettings get pad => widget.pad;
  bool enabled(String key) => pad.appearance[key] != false;
  @override
  Widget build(BuildContext context) => Positioned.fill(
      child: SafeArea(
          child: LayoutBuilder(
              builder: (ctx, box) => ListenableBuilder(
                  listenable:
                      Listenable.merge([widget.controls, pad.editDrag, pad]),
                  builder: (ctx, _) {
                    final size = box.biggest;
                    final wide = size.width > size.height;
                    final key = wide ? 'wide' : 'tall';
                    final saved = pad.appearance['editBarPositions'] as Map?;
                    if (lastSaved != null && saved == null) position = null;
                    lastSaved = saved;
                    if (viewport != size) {
                      viewport = size;
                      position = null;
                    }
                    if (position == null) {
                      final p = enabled('barRemember') && saved != null
                          ? saved[key]
                          : null;
                      position = p is List
                          ? Offset(p[0] * size.width, p[1] * size.height)
                          : Offset(size.width / 2, size.height);
                    }
                    final side = pad.appearance['editBarVertical'] == true;
                    final small = folded && enabled('barFold');
                    final length = small ? 42.0 : 322.0;
                    final extent = side
                        ? Size(42, length.clamp(0.0, size.height))
                        : Size(length.clamp(0.0, size.width), 42);
                    Offset limit(Offset p) => Offset(
                        p.dx.clamp(
                            extent.width / 2, size.width - extent.width / 2),
                        p.dy.clamp(extent.height / 2,
                            size.height - extent.height / 2));
                    Rect at(Offset center) => Rect.fromCenter(
                        center: limit(center),
                        width: extent.width,
                        height: extent.height);
                    var rect = at(position!);
                    final moving = pad.editDrag.value;
                    if (enabled('barAvoid') && !dragging && moving == null) {
                      double score(Rect candidate) =>
                          widget.controls.value.fold<double>(0, (s, r) {
                            final overlap = candidate.inflate(5).intersect(r);
                            return s +
                                (overlap.isEmpty
                                    ? 0
                                    : overlap.width * overlap.height);
                          });
                      var best = score(rect);
                      if (best > 0) {
                        for (final x in [0.0, size.width / 2, size.width]) {
                          for (final y in [0.0, size.height]) {
                            final option = at(Offset(x, y));
                            final cost = score(option);
                            if (cost < best) {
                              best = cost;
                              rect = option;
                            }
                          }
                        }
                      }
                    }
                    final hidden = moving != null &&
                        enabled('barFade') &&
                        rect.overlaps(moving);
                    final near = moving != null &&
                        enabled('barFade') &&
                        rect.inflate(42).overlaps(moving);
                    Widget button(
                            IconData icon, String title, VoidCallback? fn) =>
                        IconButton(
                            tooltip: title,
                            icon: Icon(icon, size: 19),
                            constraints: const BoxConstraints.tightFor(
                                width: 36, height: 38),
                            padding: EdgeInsets.zero,
                            onPressed: fn);
                    final handle = GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: enabled('barFold')
                            ? () => setState(() => folded = !folded)
                            : null,
                        onPanStart: (_) => setState(() {
                              dragging = true;
                              position = rect.center;
                            }),
                        onPanUpdate: (d) => setState(
                            () => position = limit(position! + d.delta)),
                        onPanEnd: (_) {
                          final p = position!;
                          final bounds = at(p);
                          final distances = [
                            bounds.left,
                            size.width - bounds.right,
                            bounds.top,
                            size.height - bounds.bottom
                          ];
                          final edge = distances.indexOf(
                              distances.reduce((a, b) => a < b ? a : b));
                          setState(() {
                            dragging = false;
                            if (enabled('barDock'))
                              position = [
                                Offset(0, p.dy),
                                Offset(size.width, p.dy),
                                Offset(p.dx, 0),
                                Offset(p.dx, size.height)
                              ][edge];
                          });
                          if (enabled('barRemember'))
                            pad.updateStyle('editBarPositions', {
                              ...?saved?.cast<String, dynamic>(),
                              key: [
                                position!.dx / size.width,
                                position!.dy / size.height
                              ]
                            });
                        },
                        onPanCancel: () => setState(() => dragging = false),
                        child: SizedBox.square(
                            dimension: 36,
                            child: Icon(
                                small
                                    ? Icons.edit_outlined
                                    : Icons.drag_indicator,
                                size: 19)));
                    final axis = side ? Axis.vertical : Axis.horizontal;
                    return Stack(children: [
                      Positioned.fromRect(
                          rect: rect,
                          child: IgnorePointer(
                              ignoring: hidden,
                              child: AnimatedOpacity(
                                  duration: rdEffects.time(100),
                                  opacity: hidden
                                      ? 0
                                      : near
                                          ? .35
                                          : 1,
                                  child: Material(
                                      color: Theme.of(ctx).colorScheme.surface,
                                      borderRadius: RdStyle.controlRadius,
                                      clipBehavior: Clip.antiAlias,
                                      child: SingleChildScrollView(
                                          scrollDirection: axis,
                                          child: Flex(
                                              direction: axis,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                handle,
                                                if (!small) ...[
                                                  button(
                                                      Icons.undo,
                                                      '撤销',
                                                      pad.canRewind
                                                          ? () => pad.rewind()
                                                          : null),
                                                  button(
                                                      Icons.redo,
                                                      '重做',
                                                      pad.canRedo
                                                          ? () => pad.rewind(
                                                              redo: true)
                                                          : null),
                                                  button(
                                                      Icons.select_all,
                                                      '批量编辑',
                                                      () => widget.withInput(
                                                          () =>
                                                              showBatchControls(
                                                                  ctx, pad))),
                                                  ControlHold(
                                                      delay: ControlPadSettings
                                                          .instance.holdDelay,
                                                      onLongPress: () =>
                                                          showEditAssistance(
                                                              ctx, pad),
                                                      child: IconButton(
                                                          icon: Icon(
                                                              Icons.grid_4x4,
                                                              size: 19,
                                                              color: pad.dragOptions(true)['guides'] == true
                                                                  ? Theme.of(ctx)
                                                                      .colorScheme
                                                                      .primary
                                                                  : null),
                                                          constraints:
                                                              const BoxConstraints.tightFor(
                                                                  width: 36,
                                                                  height: 38),
                                                          padding:
                                                              EdgeInsets.zero,
                                                          onPressed: () =>
                                                              pad.changeDrag(true, 'guides', pad.dragOptions(true)['guides'] != true))),
                                                  button(Icons.tune, '控制布局',
                                                      widget.edit),
                                                  RdMenu.button(ctx,
                                                      icon: const Icon(
                                                          Icons.more_vert,
                                                          size: 19),
                                                      onSelected: (v) {
                                                        if (v == 'axis') {
                                                          pad.updateStyle(
                                                              'editBarVertical',
                                                              !side);
                                                        }
                                                        if (v == 'arrange')
                                                          showAutoArrange(
                                                              ctx, pad);
                                                        if (v == 'reset')
                                                          pad.resetPositions(
                                                              wide);
                                                        if (v == 'settings')
                                                          showEditAssistance(
                                                              ctx, pad);
                                                        if (v == 'cancel')
                                                          pad.cancelEdit();
                                                      },
                                                      itemBuilder: (_) => [
                                                            RdMenu.option(
                                                                ctx,
                                                                'axis',
                                                                side
                                                                    ? '改为横排'
                                                                    : '改为竖排',
                                                                icon: Icons
                                                                    .swap_horiz),
                                                            RdMenu.option(
                                                                ctx,
                                                                'settings',
                                                                '编辑辅助设置',
                                                                icon:
                                                                    Icons.tune),
                                                            RdMenu.option(
                                                                ctx,
                                                                'arrange',
                                                                '自动排列',
                                                                icon: Icons
                                                                    .grid_view),
                                                            RdMenu.option(ctx,
                                                                'reset', '重置位置',
                                                                icon: Icons
                                                                    .restore),
                                                            RdMenu.option(
                                                                ctx,
                                                                'cancel',
                                                                '取消本次编辑',
                                                                icon:
                                                                    Icons.close,
                                                                danger: true),
                                                          ]),
                                                  button(Icons.check, '完成',
                                                      () => pad.setLocked(true))
                                                ]
                                              ]))))))
                    ]);
                  }))));
}

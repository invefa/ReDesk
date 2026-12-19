import 'package:flutter_hbb/models/session_actions.dart';
import '../ui/toolbar_actions.dart';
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
import '../../models/toolbar_settings.dart';
import '../../utils/image.dart';
import '../widgets/dialog.dart';
import '../widgets/custom_scale_widget.dart';
import '../widgets/remote_orientation_button.dart';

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
  final _actionsKey = GlobalKey();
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

  final _chatKey = GlobalKey();
  final _pad = ControlPadSettings.instance;
  final _panelKey = GlobalKey<_KeyHelpToolsState>();
  final _panelHeight = ValueNotifier<EdgeInsets>(EdgeInsets.zero);
  void _panelChanged(EdgeInsets height) {
    if (mounted) _panelHeight.value = height;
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
    if (!_pad.locked && _pad.enabled) {
      _pad.setLocked(true);
      return;
    }
    if (_backWindow?.isActive == true) {
      _backWindow?.cancel();
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      clientClose(sessionId, gFFI);
      return;
    }
    const window = Duration(seconds: 2);
    _backWindow = Timer(window, () {
      _backWindow = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('再按一次返回，确认退出远程会话'),
        duration: window,
        behavior: SnackBarBehavior.floating));
  }

  RelativeRect _menuPosition(GlobalKey key, int count) {
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject() as RenderBox;
    final button = key.currentContext!.findRenderObject() as RenderBox;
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

  bool _showBar = !isWebDesktop;
  bool _showGestureHelp = false;
  double _panScale = 1;
  bool _tuckToolbar = false;
  String _value = '';
  Orientation? _currentOrientation;
  final _uniqueKey = UniqueKey();
  Timer? _iosKeyboardWorkaroundTimer;

  final _blockableOverlayState = BlockableOverlayState();
  Offset? _floatingDragPosition;
  Size? _floatingViewport;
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
  ToolbarSettings get _toolbarSettings => ToolbarSettings.instance;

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
    _toolbarSettings.addListener(_onToolbarSettingsChanged);
    _pad.addListener(_onToolbarSettingsChanged);
    gFFI.ffiModel.updateEventListener(sessionId, widget.id);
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
    gFFI.qualityMonitorModel.checkShowQualityMonitor(sessionId);
    keyboardSubscription =
        keyboardVisibilityController.onChange.listen(onSoftKeyboardChanged);
    gFFI.chatModel
        .changeCurrentKey(MessageKey(widget.id, ChatModel.clientModeID));
    _blockableOverlayState.applyFfi(gFFI);
    gFFI.imageModel.addCallbackOnFirstImage((String peerId) {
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
          _updateToolbar(() {
            _showBar = !_showBar || _tuckToolbar || _showGestureHelp;
            _tuckToolbar = false;
            _showGestureHelp = false;
          });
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
    _pad.panMode = false;
    _panelHeight.dispose();
    _toolbarRevision.dispose();
    _toolbarSettings.removeListener(_onToolbarSettingsChanged);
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restoreImmersive();
      trySyncClipboard();
    } else {
      if (state == AppLifecycleState.paused) _backWindow?.cancel();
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

  // to-do: It should be better to use transparent color instead of the bgColor.
  // But for now, the transparent color will cause the canvas to be white.
  // I'm sure that the white color is caused by the Overlay widget in BlockableOverlay.
  // But I don't know why and how to fix it.
  Widget emptyOverlay(Color bgColor) => BlockableOverlay(
        /// the Overlay key will be set with _blockableOverlayState in BlockableOverlay
        /// see override build() in [BlockableOverlay]
        state: _blockableOverlayState,
        underlying: Container(
          color: bgColor,
        ),
      );

  void onSoftKeyboardChanged(bool visible) {
    if (!mounted) return;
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
      _timer?.cancel();
      _timer = Timer(kMobileDelaySoftKeyboardFocus, () {
        if (mounted && _showEdit && !gFFI.chatModel.inputNode.hasFocus)
          _mobileFocusNode.requestFocus();
      });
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
  Future<void> _editControls() async {
    if (_editingControls) return;
    _editingControls = true;
    try {
      await gFFI.invokeMethod('enable_soft_keyboard', true);
      if (mounted) await showSessionControls(context, gFFI);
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
      _updateToolbar(() => _showEdit = true);
      _timer?.cancel();
      _timer = Timer(kMobileDelaySoftKeyboardFocus, () {
        if (mounted && _showEdit && !gFFI.chatModel.inputNode.hasFocus)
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
    final keyboardIsVisible =
        keyboardVisibilityController.isVisible && _showEdit;
    final floatingToolbar = _toolbarSettings.floatingToolbar;
    final showActionButton = !floatingToolbar &&
        (!_showBar || keyboardIsVisible || _showGestureHelp);

    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (popped, result) {
          if (!popped) _handleBack();
        },
        child: Scaffold(
          extendBody: false,
          // workaround for https://github.com/rustdesk/rustdesk/issues/3131
          floatingActionButtonLocation: keyboardIsVisible
              ? FABLocation(FloatingActionButtonLocation.endFloat, 0, -35)
              : null,
          floatingActionButton: !showActionButton
              ? null
              : FloatingActionButton(
                  mini: !keyboardIsVisible,
                  child: Icon(
                    (keyboardIsVisible || _showGestureHelp)
                        ? Icons.expand_more
                        : Icons.expand_less,
                    color: Colors.white,
                  ),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  onPressed: () {
                    _updateToolbar(() {
                      if (keyboardIsVisible) {
                        _showEdit = false;
                        gFFI.invokeMethod("enable_soft_keyboard", false);
                        _mobileFocusNode.unfocus();
                        _physicalFocusNode.requestFocus();
                      } else if (_showGestureHelp) {
                        _showGestureHelp = false;
                      } else {
                        _showBar = !_showBar;
                      }
                    });
                  }),
          bottomNavigationBar:
              floatingToolbar || keyboardIsVisible || _showGestureHelp
                  ? null
                  : Obx(() => Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          gFFI.ffiModel.pi.isSet.isTrue &&
                                  gFFI.ffiModel.waitForFirstImage.isTrue
                              ? emptyOverlay(MyTheme.canvasColor)
                              : () {
                                  gFFI.ffiModel.tryShowAndroidActionsOverlay();
                                  return Offstage();
                                }(),
                          gFFI.ffiModel.pi.isSet.isFalse
                              ? emptyOverlay(MyTheme.canvasColor)
                              : Offstage(),
                        ],
                      )),
          body: Stack(
            children: [
              Positioned.fill(
                  child: Obx(
                () => getRawPointerAndKeyBody(Overlay(
                  initialEntries: [
                    OverlayEntry(builder: (context) {
                      return Container(
                        color: kColorCanvas,
                        child: isWebDesktop
                            ? getBodyForDesktopWithListener()
                            : SafeArea(
                                child: OrientationBuilder(
                                    builder: (ctx, orientation) {
                                  orientation = MediaQuery.orientationOf(ctx);
                                  if (_currentOrientation != orientation) {
                                    _currentOrientation = orientation;
                                    _orientationTimer?.cancel();
                                    _orientationTimer = Timer(
                                        const Duration(milliseconds: 200), () {
                                      gFFI.dialogManager
                                          .resetMobileActionsOverlay(ffi: gFFI);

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
                )),
              )),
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

  double _floatingToolbarWidth(
      double available, ToolbarSettings toolbar, FfiModel ffiModel) {
    var buttons = 1;
    if (toolbar.showDisplaySettings &&
        bind.mainGetBuildinOption(key: kOptionHideToolbarDisplaySettings) !=
            'Y') {
      buttons++;
    }
    if (!(isWebDesktop || ffiModel.viewOnly || !ffiModel.keyboard)) {
      if (toolbar.showKeyboard) buttons++;
      if (toolbar.showInputMode &&
          (gFFI.ffiModel.isPeerAndroid ||
              bind.mainGetBuildinOption(
                      key: kOptionHideToolbarKeyboardSettings) !=
                  'Y')) {
        buttons++;
      }
    }
    if (!isWeb && toolbar.showChat) buttons++;
    if (isAndroid && toolbar.showOrientation) buttons++;
    buttons += 2;
    return ((toolbar.floatingToolbar ? 24 : 12) +
            buttons * (_pad.compact ? 36.0 : 48.0))
        .clamp(0.0, available.abs())
        .toDouble();
  }

  Color _toolbarInk(ToolbarSettings toolbar) =>
      toolbar.backgroundStyle == 'theme' &&
              toolbar.iconStyle == 'white' &&
              Theme.of(context).brightness == Brightness.light
          ? const Color(0xff253550)
          : toolbar.iconColor;
  List<Widget> _orderedButtons(List<Widget> buttons) {
    final order = toolbarOrder(_pad.appearance['order']);
    int rank(Widget button) {
      final key = button.key;
      if (key == _chatKey) return order.indexOf('chat');
      if (key == _actionsKey) return order.indexOf('more');
      return order.indexOf(key is ValueKey<String> ? key.value : 'rotate');
    }

    return buttons..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  Widget getBottomAppBar({bool vertical = false}) {
    final direction = vertical ? Axis.vertical : Axis.horizontal;
    final ffiModel = Provider.of<FfiModel>(context);
    final toolbar = _toolbarSettings;
    final iconSize = _pad.compact ? 20.0 : 24.0;
    final bar = BottomAppBar(
        height: _pad.compact ? 40 : 58,
        padding: EdgeInsets.zero,
        elevation: 10,
        color: (toolbar.backgroundOverride ??
                (Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xff22262e)
                    : const Color(0xfff5f7fb)))
            .withOpacity(toolbar.opacityFactor),
        child: Theme(
          data: Theme.of(context).copyWith(
              iconTheme:
                  IconThemeData(size: iconSize, color: _toolbarInk(toolbar)),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity:
                  _pad.compact ? VisualDensity.compact : VisualDensity.standard,
              iconButtonTheme: IconButtonThemeData(
                  style: IconButton.styleFrom(
                      iconSize: iconSize,
                      padding: EdgeInsets.zero,
                      fixedSize: Size.square(_pad.compact ? 36 : 48),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap))),
          child: Flex(
            direction: direction,
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              if (toolbar.floatingToolbar)
                SizedBox(
                    width: vertical ? null : 24,
                    height: vertical ? 24 : null,
                    child: Tooltip(
                        message: '拖动工具栏',
                        child: Icon(Icons.drag_indicator,
                            size: iconSize,
                            color: _toolbarInk(toolbar).withOpacity(.65)))),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: direction,
                  child: Flex(
                      direction: direction,
                      children: _orderedButtons(<Widget>[
                            IconButton(
                              key: const ValueKey('disconnect'),
                              color: _toolbarInk(toolbar),
                              tooltip: toolbarActions['disconnect'],
                              icon: Icon(Icons.logout_rounded),
                              onPressed: () {
                                clientClose(sessionId, gFFI);
                              },
                            ),
                            if (toolbar.showDisplaySettings &&
                                bind.mainGetBuildinOption(
                                        key:
                                            kOptionHideToolbarDisplaySettings) !=
                                    'Y')
                              IconButton(
                                key: const ValueKey('display'),
                                color: _toolbarInk(toolbar),
                                tooltip: toolbarActions['display'],
                                icon: Icon(Icons.desktop_windows_outlined),
                                onPressed: () {
                                  setState(() => _showEdit = false);
                                  showOptions(
                                      context, widget.id, gFFI.dialogManager);
                                },
                              )
                          ] +
                          (isWebDesktop ||
                                  ffiModel.viewOnly ||
                                  !ffiModel.keyboard
                              ? []
                              : gFFI.ffiModel.isPeerAndroid
                                  ? [
                                      if (toolbar.showKeyboard)
                                        IconButton(
                                            key: const ValueKey('keyboard'),
                                            tooltip: toolbarActions['keyboard'],
                                            color: _toolbarInk(toolbar),
                                            icon: Icon(Icons.keyboard_outlined),
                                            onPressed: openKeyboard),
                                      if (toolbar.showInputMode)
                                        IconButton(
                                          key: const ValueKey('controls'),
                                          color: _toolbarInk(toolbar),
                                          tooltip: '安卓控制',
                                          icon: const Icon(Icons.build),
                                          onPressed: () => gFFI.dialogManager
                                              .toggleMobileActionsOverlay(
                                                  ffi: gFFI),
                                        )
                                    ]
                                  : [
                                      if (toolbar.showKeyboard)
                                        IconButton(
                                            key: const ValueKey('keyboard'),
                                            tooltip: toolbarActions['keyboard'],
                                            color: _toolbarInk(toolbar),
                                            icon: Icon(Icons.keyboard_outlined),
                                            onPressed: openKeyboard),
                                      if (toolbar.showInputMode &&
                                          bind.mainGetBuildinOption(
                                                  key:
                                                      kOptionHideToolbarKeyboardSettings) !=
                                              'Y')
                                        IconButton(
                                          key: const ValueKey('controls'),
                                          color: _toolbarInk(toolbar),
                                          icon: const Icon(
                                              Icons.sports_esports_outlined),
                                          tooltip: toolbarActions['controls'],
                                          onPressed: () async {
                                            await _editControls();
                                            _updateToolbar(() {});
                                          },
                                        ),
                                    ]) +
                          (isWeb
                              ? []
                              : <Widget>[
                                  if (toolbar.showChat)
                                    IconButton(
                                      key: _chatKey,
                                      tooltip: _voiceAvailable
                                          ? toolbarActions['chat']
                                          : '聊天',
                                      color: _toolbarInk(toolbar),
                                      icon: Obx(() => Badge(
                                          isLabelVisible:
                                              gFFI.chatModel.remoteUnread.value,
                                          child: Icon(
                                              Icons.chat_bubble_outline_rounded,
                                              size: iconSize))),
                                      onPressed: () => _voiceAvailable
                                          ? showChatOptions(widget.id)
                                          : onPressedTextChat(widget.id),
                                    )
                                ]) +
                          [
                            if (isAndroid && toolbar.showOrientation)
                              IconTheme.merge(
                                  data: IconThemeData(
                                      color: _toolbarInk(toolbar),
                                      size: iconSize),
                                  child: const RemoteOrientationButton()),
                            IconButton(
                              color: _toolbarInk(toolbar),
                              key: _actionsKey,
                              tooltip: toolbarActions['more'],
                              icon: Icon(Icons.more_horiz_rounded),
                              onPressed: () {
                                setState(() => _showEdit = false);
                                showActions(widget.id);
                              },
                            ),
                          ])),
                ),
              ),
              Obx(() => IconButton(
                    color: _toolbarInk(toolbar),
                    tooltip: '收起工具栏',
                    icon: Icon(Icons.expand_more),
                    onPressed: gFFI.ffiModel.waitForFirstImage.isTrue
                        ? null
                        : () {
                            _updateToolbar(() => _showBar = !_showBar);
                          },
                  )),
            ],
          ),
        ));
    return bar;
  }

  ({Offset min, Offset max}) _floatingRange(
      Size screen, EdgeInsets padding, Size item) {
    const margin = 10.0;
    final min = Offset(margin, padding.top + 8);
    final max = Offset(
      (screen.width - item.width - margin).clamp(min.dx, double.infinity),
      (screen.height - padding.bottom - item.height - margin)
          .clamp(min.dy, double.infinity),
    );
    return (min: min, max: max);
  }

  Offset _floatingSavedPosition(
      ToolbarSettings toolbar, ({Offset min, Offset max}) range) {
    final saved = _pad.toolbarPositions[
        MediaQuery.orientationOf(context) == Orientation.landscape];
    return Offset(
      range.min.dx +
          (saved?.dx ?? toolbar.floatingXFrac) * (range.max.dx - range.min.dx),
      range.min.dy +
          (saved?.dy ?? toolbar.floatingYFrac) * (range.max.dy - range.min.dy),
    );
  }

  Future<void> _finishFloatingDrag(ToolbarSettings toolbar, Offset current,
      ({Offset min, Offset max}) range) async {
    final distances = [
      current.dx - range.min.dx,
      range.max.dx - current.dx,
      current.dy - range.min.dy,
      range.max.dy - current.dy,
    ];
    var edge = 0;
    for (var i = 1; i < distances.length; i++) {
      if (distances[i] < distances[edge]) edge = i;
    }
    final snapped = !toolbar.snapToEdge
        ? current
        : Offset(
            edge == 0
                ? range.min.dx
                : edge == 1
                    ? range.max.dx
                    : current.dx,
            edge == 2
                ? range.min.dy
                : edge == 3
                    ? range.max.dy
                    : current.dy,
          );
    _updateToolbar(() => _floatingDragPosition = null);
    await _pad.saveToolbar(
        MediaQuery.orientationOf(context) == Orientation.landscape,
        Offset(
          range.max.dx > range.min.dx
              ? (snapped.dx - range.min.dx) / (range.max.dx - range.min.dx)
              : 0.5,
          range.max.dy > range.min.dy
              ? (snapped.dy - range.min.dy) / (range.max.dy - range.min.dy)
              : 0.5,
        ));
    _updateToolbar(() {});
  }

  Widget _surface(Widget child, {bool round = false}) {
    final prefs = _pad.appearance;
    final framed = Container(
        foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(round ? 40 : 14),
            border: !rdEffects.frame(
                    round
                        ? 'ball'
                        : _toolbarSettings.floatingToolbar
                            ? 'float'
                            : 'fixed',
                    legacy: prefs['border'] != false)
                ? null
                : Border.all(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(.22))),
        child: child);
    if (prefs['fade'] == false || !_pad.locked) return framed;
    final cursor = gFFI.cursorModel;
    final canvas = gFFI.canvasModel;
    return Builder(
        builder: (viewportContext) => CursorFade(
            radius: _pad.fadeRadius,
            position: () => CursorViewport.global(
                viewportContext,
                cursor.getCursorViewportPosition(
                    canvas.x, canvas.y + canvas.getAdjustY())),
            changes: Listenable.merge([cursor, canvas]),
            opacity: _pad.fadeOpacity,
            child: framed));
  }

  Widget _floatingBall(Size viewport, ToolbarSettings toolbar) {
    final size = _pad.compact ? 38.0 : 48.0;
    final item = Size.square(size);
    final range = _floatingRange(viewport, EdgeInsets.zero, item);
    final position =
        _floatingDragPosition ?? _floatingSavedPosition(toolbar, range);
    final media = MediaQuery.of(context);
    _syncFloatingOverlay(
        (position +
                Offset(media.padding.left,
                    media.padding.top + _panelHeight.value.top)) &
            item,
        media.size);
    final color = Color.alphaBlend(
      (toolbar.backgroundOverride ??
              (Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xff22262e)
                  : const Color(0xfff5f7fb)))
          .withOpacity(toolbar.opacityFactor),
      const Color(0xFF17191D),
    );
    return Positioned(
      left: position.dx,
      top: position.dy,
      width: size,
      height: size,
      child: Semantics(
        button: true,
        label: 'Show remote toolbar',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _updateToolbar(() {
            _showGestureHelp = false;
            _tuckToolbar = false;
            _showBar = true;
            _floatingDragPosition = null;
          }),
          onPanStart: (_) =>
              _updateToolbar(() => _floatingDragPosition = position),
          onPanUpdate: (details) {
            _updateToolbar(() {
              final from = _floatingDragPosition ?? position;
              _floatingDragPosition = Offset(
                (from.dx + details.delta.dx)
                    .clamp(range.min.dx, range.max.dx)
                    .toDouble(),
                (from.dy + details.delta.dy)
                    .clamp(range.min.dy, range.max.dy)
                    .toDouble(),
              );
            });
          },
          onPanEnd: (_) => _finishFloatingDrag(
            toolbar,
            _floatingDragPosition ?? position,
            range,
          ),
          onPanCancel: () => _updateToolbar(() => _floatingDragPosition = null),
          child: _surface(
              DecoratedBox(
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Tooltip(
                    message: '展开工具栏',
                    child: Icon(Icons.drag_indicator,
                        color: _toolbarInk(toolbar), size: 22)),
              ),
              round: true),
        ),
      ),
    );
  }

  Widget _floatingOverlayWidget(FfiModel ffiModel, Size viewport) {
    final toolbar = _toolbarSettings;
    if (_floatingViewport != viewport) {
      _floatingViewport = viewport;
      _floatingDragPosition = null;
    }
    if (!_showBar || _showGestureHelp || _tuckToolbar) {
      return Stack(
          key: ValueKey(viewport),
          children: [_floatingBall(viewport, toolbar)]);
    }
    final axis = _pad.appearance['axis'];
    final fixed = !toolbar.floatingToolbar;
    final vertical = !fixed &&
        (axis == 'vertical' ||
            (axis == 'auto' && viewport.width > viewport.height));
    final length = _floatingToolbarWidth(
        ((vertical ? viewport.height : viewport.width) - 24)
            .clamp(1.0, double.infinity),
        toolbar,
        ffiModel);
    final thickness = _pad.compact ? 40.0 : 58.0;
    final barWidth = vertical ? thickness : length;
    final barHeight = vertical ? length : thickness;
    final item = Size(barWidth, barHeight);
    final range = _floatingRange(viewport, EdgeInsets.zero, item);
    final position = fixed
        ? Offset((viewport.width - item.width) / 2, range.max.dy)
        : _floatingDragPosition ?? _floatingSavedPosition(toolbar, range);
    final screen = MediaQuery.of(context).size;
    final origin = Offset(MediaQuery.of(context).padding.left,
        MediaQuery.of(context).padding.top + _panelHeight.value.top);
    _syncFloatingOverlay(
        Rect.fromLTWH(position.dx + origin.dx, position.dy + origin.dy,
            barWidth, barHeight),
        screen);
    final color = Color.alphaBlend(
      (toolbar.backgroundOverride ??
              (Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xff22262e)
                  : const Color(0xfff5f7fb)))
          .withOpacity(toolbar.opacityFactor),
      const Color(0xFF17191D),
    );
    if (fixed) {
      return Stack(children: [
        Positioned(
            left: position.dx,
            top: position.dy,
            width: barWidth,
            height: barHeight,
            child: _surface(Material(
                color: color,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: (getBottomAppBar() as BottomAppBar).child))))
      ]);
    }
    return Stack(key: ValueKey(viewport), children: [
      Positioned(
        left: position.dx,
        top: position.dy,
        width: barWidth,
        height: barHeight,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanStart: (_) =>
              _updateToolbar(() => _floatingDragPosition = position),
          onPanUpdate: (details) {
            _updateToolbar(() {
              final from = _floatingDragPosition ?? position;
              _floatingDragPosition = Offset(
                (from.dx + details.delta.dx)
                    .clamp(range.min.dx, range.max.dx)
                    .toDouble(),
                (from.dy + details.delta.dy)
                    .clamp(range.min.dy, range.max.dy)
                    .toDouble(),
              );
            });
          },
          onPanEnd: (_) => _finishFloatingDrag(
            toolbar,
            _floatingDragPosition ?? position,
            range,
          ),
          onPanCancel: () => _updateToolbar(() => _floatingDragPosition = null),
          child: _surface(ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: ColoredBox(
              color: color,
              child:
                  (getBottomAppBar(vertical: vertical) as BottomAppBar).child,
            ),
          )),
        ),
      ),
    ]);
  }

  void _onToolbarSettingsChanged() {
    _floatingDragPosition = null;
    if (mounted) _updateToolbar(() {});
  }

  bool get showCursorPaint =>
      !gFFI.ffiModel.isPeerAndroid &&
      !gFFI.canvasModel.cursorEmbedded &&
      !gFFI.inputModel.relativeMouseMode.value;

  // The key bar sits above the canvas, outside its gesture region: a touch on the bar must not
  // also reach the canvas recognizers, which would send it to the remote as a mouse event.
  // The cursor and the touch-mode virtual mouse stay above the bar, as they were inside the canvas
  // stack. The mouse-mode virtual mouse stays inside the region: see getBodyForMobile.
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
                            ffi: gFFI, child: getBodyForMobile())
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
                          listenable: _pad,
                          builder: (context, _) => Consumer<FfiModel>(
                              builder: (context, peer, _) =>
                                  peer.keyboard && !peer.viewOnly
                                      ? FloatingControlPad(ffi: gFFI)
                                      : const SizedBox.shrink())),
                      ListenableBuilder(
                          listenable: _pad,
                          builder: (context, _) => _pad.panMode
                              ? Align(
                                  alignment: Alignment.topCenter,
                                  child: FilledButton.icon(
                                      onPressed: _pad.togglePan,
                                      icon: const Icon(Icons.pan_tool_outlined),
                                      label: const Text('结束移动画面')))
                              : const SizedBox.shrink()),
                      ListenableBuilder(
                          listenable: _pad,
                          builder: (context, _) => _pad.enabled && !_pad.locked
                              ? Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Material(
                                      color:
                                          Theme.of(context).colorScheme.surface,
                                      borderRadius: BorderRadius.circular(12),
                                      child: Wrap(
                                          alignment: WrapAlignment.center,
                                          children: [
                                            IconButton(
                                                tooltip: '编辑按钮与大小',
                                                icon: const Icon(Icons.tune),
                                                onPressed: () =>
                                                    _editControls()),
                                            IconButton(
                                                tooltip: '对齐辅助线',
                                                isSelected: _pad.align,
                                                icon:
                                                    const Icon(Icons.grid_4x4),
                                                onPressed: () =>
                                                    _pad.setAlign(!_pad.align)),
                                            Builder(builder: (ctx) {
                                              final wide =
                                                  MediaQuery.orientationOf(
                                                          ctx) ==
                                                      Orientation.landscape;
                                              return IconButton(
                                                  tooltip: '撤销位置调整',
                                                  icon: const Icon(
                                                      Icons.undo_rounded),
                                                  onPressed: _pad.canUndo(wide)
                                                      ? () => _pad
                                                          .undoPosition(wide)
                                                      : null);
                                            }),
                                            IconButton(
                                                tooltip: '重置位置',
                                                icon: const Icon(
                                                    Icons.restart_alt),
                                                onPressed: () => _pad
                                                    .resetPositions(MediaQuery
                                                            .orientationOf(
                                                                context) ==
                                                        Orientation.landscape)),
                                            FilledButton.icon(
                                                icon: const Icon(Icons.lock),
                                                label: const Text('锁定位置'),
                                                onPressed: () =>
                                                    _pad.setLocked(true))
                                          ])))
                              : const SizedBox.shrink()),
                      Positioned.fill(
                          child: QualityFloat(gFFI.qualityMonitorModel)),
                      Positioned.fill(
                        child: ValueListenableBuilder<int>(
                          valueListenable: _toolbarRevision,
                          builder: (context, _, __) {
                            final model = Provider.of<FfiModel>(context);
                            if ((_pad.enabled && !_pad.locked) ||
                                !_toolbarSettings.floatingToolbar &&
                                    (!_showBar ||
                                        _showGestureHelp ||
                                        _tuckToolbar ||
                                        (keyboardVisibilityController
                                                .isVisible &&
                                            _showEdit) ||
                                        model.pi.displays.isEmpty)) {
                              _syncFloatingOverlay(null, Size.zero);
                              return const SizedBox.shrink();
                            }
                            return LayoutBuilder(
                                builder: (context, constraints) =>
                                    _floatingOverlayWidget(
                                        model, constraints.biggest));
                          },
                        ),
                      ),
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
                      autofocus: true,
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
                          const Expanded(
                              child: Text('连接信息', style: RdStyle.panelTitle)),
                          CloseButton()
                        ]),
                        for (final row in [
                          (
                            '连接方式',
                            peer.direct == null
                                ? null
                                : peer.direct!
                                    ? '直连'
                                    : '中继'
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
                                Text(row.$1),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Text(
                                        row.$2?.isNotEmpty == true
                                            ? row.$2!
                                            : '—',
                                        textAlign: TextAlign.end))
                              ]))
                      ]);
                })));
  }

  void showActions(String id) async {
    final mobileActionMenus = [
      TTextMenu(child: const Text('连接信息'), onPressed: _connectionInfo),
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
        position: _menuPosition(_actionsKey, more.length),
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

  showChatOptions(String id) async {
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
      if (!mounted || _chatKey.currentContext == null) return;
      var index = await showMenu(
        popUpAnimationStyle: rdEffects.animation,
        shape: RdMenu.shape(context),
        surfaceTintColor: Colors.transparent,
        constraints: RdMenu.bounds,
        context: context,
        position: _menuPosition(_chatKey, menuItems.length),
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
  final ValueChanged<EdgeInsets> onHeight;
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
    if (!mounted || !restore || focus?.context == null) return;
    focus!.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && focus.hasFocus)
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
              timers[id] = Timer(const Duration(milliseconds: 380), () {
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
        widget.onHeight(insets);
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
          GestureDetector(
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
      final panel = Container(
          key: anchor,
          decoration: BoxDecoration(
              color: const Color(0xff20262e).withOpacity(profile['opacity']),
              borderRadius: BorderRadius.circular(collapsed ? 10 : 0)),
          foregroundDecoration: rdEffects.frame('keyboard')
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(collapsed ? 10 : 0),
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
    return CustomPaint(
      painter: ImagePainter(
          image: m.image, x: c.x / s, y: (c.y + adjust) / s, scale: s),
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
          dialogManager.dismissAll();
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

  dialogManager.show((setState, close, context) {
    final resolution = getResolutionMenu(gFFI, id, () => close());
    final virtual = getVirtualDisplayMenu(gFFI, id, () => close());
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
            onTap: () => setPrivacyModeDialog(dialogManager, privacyModeList,
                privacyModeState, () => close()))
    ];
    return RdPanel(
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
          if (codecRadios.isNotEmpty) RdDisplayGroup('视频编码', codecRadios),
          if (links.isNotEmpty) RdSection('显示管理', links),
          if (cursorToggles.isNotEmpty)
            RdDisplayToggles('鼠标与指针', cursorToggles),
          if (displayToggles.isNotEmpty)
            RdDisplayToggles('显示选项', displayToggles),
        ]);
  }, clickMaskDismiss: true, backDismiss: true).then((value) {
    _disableAndroidSoftKeyboard();
  });
}

TTextMenu? getVirtualDisplayMenu(FFI ffi, String id, VoidCallback closeParent) {
  if (!showVirtualDisplayMenu(ffi)) {
    return null;
  }
  return TTextMenu(
    child: Text(translate("Virtual display")),
    onPressed: () {
      ffi.dialogManager.show((setState, close, context) {
        final children = getVirtualDisplayMenuChildren(ffi, id, close);
        return RdPanel(
            title: translate('Virtual display'),
            onBack: () => close(),
            close: () {
              close();
              closeParent();
            },
            children: [RdSection('', children)]);
      }, clickMaskDismiss: true, backDismiss: true).then((value) {
        _disableAndroidSoftKeyboard();
      });
    },
  );
}

TTextMenu? getResolutionMenu(FFI ffi, String id, VoidCallback closeParent) {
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
      ffi.dialogManager.show((setState, close, context) {
        final children = resolutions
            .map((e) => RdChoice<String>(
                  Text('${e.width}x${e.height}'),
                  '${e.width}x${e.height}',
                  '${display.width}x${display.height}',
                  (value) {
                    close();
                    bind.sessionChangeResolution(
                      sessionId: ffi.sessionId,
                      display: pi.currentDisplay,
                      width: e.width,
                      height: e.height,
                    );
                  },
                ))
            .toList();
        return RdPanel(
            title: translate('Resolution'),
            onBack: () => close(),
            close: () {
              close();
              closeParent();
            },
            children: [RdSection('', children)]);
      }, clickMaskDismiss: true, backDismiss: true).then((value) {
        _disableAndroidSoftKeyboard();
      });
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

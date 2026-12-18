import '../ui/input.dart';
import 'package:flutter/services.dart';
import '../widgets/rd_ui.dart';
import '../../common/widgets/peers_view.dart';
import 'dart:async';

import 'package:auto_size_text_field/auto_size_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/connection_page_title.dart';
import 'redesk_about.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import 'package:flutter_hbb/models/peer_model.dart';

import '../../common.dart';
import '../../common/widgets/peer_tab_page.dart';
import '../../common/widgets/autocomplete.dart';
import '../../consts.dart';
import '../../models/model.dart';
import '../../models/platform_model.dart';
import 'home_page.dart';

/// Connection page for connecting to a remote peer.
class ConnectionPage extends StatefulWidget implements PageShape {
  ConnectionPage({Key? key, required this.appBarActions}) : super(key: key);

  @override
  final icon = const Icon(Icons.connected_tv);

  @override
  final title = translate("Connection");

  @override
  final List<Widget> appBarActions;

  @override
  State<ConnectionPage> createState() => _ConnectionPageState();
}

/// State for the connection page.
class _ConnectionPageState extends State<ConnectionPage> {
  /// Controller for the id input bar.
  final _idController = IDTextEditingController();
  final RxBool _idEmpty = true.obs;

  final FocusNode _idFocusNode = FocusNode();
  final TextEditingController _idEditingController = TextEditingController();

  final AllPeersLoader _allPeersLoader = AllPeersLoader();

  StreamSubscription? _uniLinksSubscription;

  // https://github.com/flutter/flutter/issues/157244
  Iterable<Peer> _autocompleteOpts = [];

  _ConnectionPageState() {
    if (!isWeb) _uniLinksSubscription = listenUniLinks();
    _idController.addListener(() {
      _idEmpty.value = _idController.text.isEmpty;
    });
    Get.put<IDTextEditingController>(_idController);
  }

  @override
  void initState() {
    super.initState();
    _allPeersLoader.init((update) {
      setState(update);
      _peerRevision.value++;
    });
    _idFocusNode.addListener(onFocusChanged);
    if (isAndroid && mainGetLocalBoolOptionSync(kOptionEnableCheckUpdate)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) checkReDesk(context, automatic: true);
      });
    }
    if (_idController.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final lastRemoteId = await bind.mainGetLastRemoteId();
        if (lastRemoteId != _idController.id) {
          setState(() {
            _idController.id = lastRemoteId;
          });
        }
      });
    }
    Get.put<TextEditingController>(_idEditingController);
  }

  @override
  Widget build(BuildContext context) {
    Provider.of<FfiModel>(context);
    return CustomScrollView(
      slivers: [
        SliverList(
            delegate: SliverChildListDelegate([
          if (isMobile)
            Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                child: Row(children: [
                  Expanded(
                      child: TextField(
                          controller: peerSearchTextController,
                          onChanged: (v) => peerSearchText.value = v.trim(),
                          textInputAction: TextInputAction.search,
                          style: const TextStyle(fontSize: 15),
                          decoration: InputDecoration(
                              hintText: '搜索设备名称或 ID',
                              isDense: true,
                              filled: true,
                              fillColor: WidgetStateColor.resolveWith(
                                  (states) => states
                                          .contains(WidgetState.focused)
                                      ? Theme.of(context)
                                          .colorScheme
                                          .primary
                                          .withOpacity(.09)
                                      : Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withOpacity(.05)),
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 12),
                              prefixIcon: const Icon(Icons.search, size: 20),
                              prefixIconConstraints:
                                  const BoxConstraints(minWidth: 40),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide.none),
                              suffixIcon: Obx(() => peerSearchText.value.isEmpty
                                  ? const SizedBox.shrink()
                                  : IconButton(
                                      icon: const Icon(Icons.close, size: 18),
                                      onPressed: () {
                                        peerSearchTextController.clear();
                                        peerSearchText.value = '';
                                      })),
                              suffixIconConstraints: const BoxConstraints(
                                  maxHeight: 44, maxWidth: 44)))),
                  const SizedBox(width: 8),
                  IconButton.filled(
                      tooltip: '添加设备',
                      onPressed: _addDevice,
                      style: IconButton.styleFrom(
                          backgroundColor:
                              Theme.of(context).colorScheme.primary,
                          foregroundColor:
                              Theme.of(context).colorScheme.onPrimary,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10))),
                      icon: const Icon(Icons.add))
                ]))
          else
            _buildRemoteIDTextField(),
        ])),
        SliverFillRemaining(
          hasScrollBody: true,
          child: PeerTabPage(),
        )
      ],
    ).marginOnly(top: 2, left: 10, right: 10);
  }

  final _peerRevision = ValueNotifier(0);

  Future<void> _addDevice() async {
    FocusScope.of(context).unfocus();
    _idController.clear();
    _idEditingController.clear();
    _allPeersLoader.getAllPeers();
    final id = await rdSheet<String>(
        context: context,
        builder: (ctx) {
          void fill(String value) {
            final text = formatID(value.trim());
            _idEditingController.value = TextEditingValue(
                text: text,
                selection: TextSelection.collapsed(offset: text.length));
          }

          void submit(String value) {
            final id = trimID(value);
            if (id.isNotEmpty && ModalRoute.of(ctx)?.isCurrent == true)
              Navigator.pop(ctx, id);
          }

          return Padding(
              padding:
                  EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
              child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: LayoutBuilder(builder: (context, box) {
                    final compact = box.maxHeight < 270 ||
                        MediaQuery.textScalerOf(context).scale(16) > 22;
                    final theme = Theme.of(context);
                    return ListenableBuilder(
                        listenable: Listenable.merge(
                            [_peerRevision, _idEditingController]),
                        builder: (context, _) {
                          final raw = _idEditingController.text;
                          final query = raw.trim().toLowerCase();
                          final id = trimID(query);
                          final matches = query.isEmpty
                              ? gFFI.recentPeersModel.peers.take(4).toList()
                              : _allPeersLoader.peers
                                  .where((peer) =>
                                      peer.id.toLowerCase().contains(id) ||
                                      [
                                        peer.alias,
                                        peer.hostname,
                                        peer.username
                                      ].any((name) =>
                                          name.toLowerCase().contains(query)))
                                  .toList();
                          final connectNow =
                              id.isEmpty ? null : () => submit(raw);
                          final input = RdInput(
                              controller: _idEditingController,
                              autofocus: true,
                              hint: '输入设备 ID 或地址',
                              formatters: [IDTextInputFormatter()],
                              onSubmitted: submit,
                              suffix: raw.isEmpty
                                  ? IconButton(
                                      tooltip: '粘贴',
                                      icon: const Icon(
                                          Icons.content_paste_rounded,
                                          size: 19),
                                      onPressed: () async {
                                        final data = await Clipboard.getData(
                                            Clipboard.kTextPlain);
                                        if (ctx.mounted &&
                                            _idEditingController.text.isEmpty &&
                                            data?.text != null)
                                          fill(data!.text!);
                                      })
                                  : IconButton(
                                      tooltip: '清除',
                                      icon: const Icon(Icons.close, size: 19),
                                      onPressed: _idEditingController.clear));
                          final header = Row(children: [
                            Expanded(
                                child: Text('添加设备',
                                    style: theme.textTheme.titleMedium)),
                            CloseButton(onPressed: () => Navigator.pop(ctx))
                          ]);
                          final entry = Row(children: [
                            Expanded(child: input),
                            if (compact) ...[
                              const SizedBox(width: 8),
                              IconButton.filled(
                                  tooltip: '连接',
                                  onPressed: connectNow,
                                  icon: const Icon(Icons.arrow_forward))
                            ]
                          ]);
                          final list = ListView.builder(
                              key: ValueKey(query),
                              shrinkWrap: true,
                              padding: EdgeInsets.zero,
                              itemCount: matches.length,
                              itemBuilder: (context, i) {
                                final peer = matches[i];
                                final name = [
                                  peer.alias,
                                  peer.hostname,
                                  peer.username
                                ].firstWhere((v) => v.isNotEmpty,
                                    orElse: () => '');
                                return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                        Icons.desktop_windows_outlined,
                                        size: 20,
                                        color:
                                            theme.colorScheme.onSurfaceVariant),
                                    title: Text(
                                        name.isEmpty ? formatID(peer.id) : name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                    subtitle: name.isEmpty
                                        ? null
                                        : Text(formatID(peer.id)),
                                    onTap: () => fill(peer.id),
                                    trailing: IconButton(
                                        tooltip: '连接',
                                        icon: const Icon(Icons.arrow_outward,
                                            size: 19),
                                        onPressed: () => submit(peer.id)));
                              });
                          return Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!compact) header,
                                ConstrainedBox(
                                    constraints: BoxConstraints(
                                        maxHeight: box.maxHeight),
                                    child: SingleChildScrollView(child: entry)),
                                if (matches.isNotEmpty) ...[
                                  if (!compact)
                                    Padding(
                                        padding: const EdgeInsets.only(
                                            top: 14, bottom: 2),
                                        child: Text(
                                            query.isEmpty ? '最近连接' : '匹配设备',
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                                    color: theme.colorScheme
                                                        .onSurfaceVariant))),
                                  Flexible(
                                      child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxHeight: 245),
                                          child: list))
                                ],
                                if (!compact) ...[
                                  const SizedBox(height: 12),
                                  FilledButton(
                                      onPressed: connectNow,
                                      child: const Text('连接'))
                                ]
                              ]);
                        });
                  })));
        });
    if (mounted && id != null) connect(context, id);
  }

  /// Callback for the connect button.
  /// Connects to the selected peer.
  void onConnect() {
    var id = _idController.id;
    connect(context, id);
  }

  void onFocusChanged() {
    _idEmpty.value = _idEditingController.text.isEmpty;
    if (_idFocusNode.hasFocus) {
      if (_allPeersLoader.needLoad) {
        _allPeersLoader.getAllPeers();
      }

      final textLength = _idEditingController.value.text.length;
      // Select all to facilitate removing text, just following the behavior of address input of chrome.
      _idEditingController.selection =
          TextSelection(baseOffset: 0, extentOffset: textLength);
    }
  }

  /// UI for the remote ID TextField.
  /// Search for a peer and connect to it if the id exists.
  Widget _buildRemoteIDTextField() {
    final submit = onConnect;
    final w = SizedBox(
      height: isMobile ? 76 : 84,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Ink(
          decoration: BoxDecoration(
            color: isMobile
                ? (Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xff232832)
                    : Colors.white)
                : Theme.of(context).cardColor,
            border: isMobile
                ? Border.all(
                    color: Theme.of(context).dividerColor.withOpacity(.22))
                : null,
            borderRadius: BorderRadius.all(Radius.circular(13)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  padding: const EdgeInsets.only(left: 16, right: 16),
                  child: RawAutocomplete<Peer>(
                    optionsBuilder: (TextEditingValue textEditingValue) {
                      if (textEditingValue.text == '') {
                        _autocompleteOpts = const Iterable<Peer>.empty();
                      } else if (_allPeersLoader.peers.isEmpty &&
                          !_allPeersLoader.isPeersLoaded) {
                        Peer emptyPeer = Peer(
                          id: '',
                          username: '',
                          hostname: '',
                          alias: '',
                          platform: '',
                          tags: [],
                          hash: '',
                          password: '',
                          forceAlwaysRelay: false,
                          rdpPort: '',
                          rdpUsername: '',
                          loginName: '',
                          device_group_name: '',
                          note: '',
                        );
                        _autocompleteOpts = [emptyPeer];
                      } else {
                        String textWithoutSpaces =
                            textEditingValue.text.replaceAll(" ", "");
                        if (int.tryParse(textWithoutSpaces) != null) {
                          textEditingValue = TextEditingValue(
                            text: textWithoutSpaces,
                            selection: textEditingValue.selection,
                          );
                        }
                        String textToFind = textEditingValue.text.toLowerCase();

                        _autocompleteOpts = _allPeersLoader.peers
                            .where((peer) =>
                                peer.id.toLowerCase().contains(textToFind) ||
                                peer.username
                                    .toLowerCase()
                                    .contains(textToFind) ||
                                peer.hostname
                                    .toLowerCase()
                                    .contains(textToFind) ||
                                peer.alias.toLowerCase().contains(textToFind))
                            .toList();
                        _allPeersLoader.queryOnlines(_autocompleteOpts);
                      }
                      return _autocompleteOpts;
                    },
                    focusNode: _idFocusNode,
                    textEditingController: _idEditingController,
                    fieldViewBuilder: (BuildContext context,
                        TextEditingController fieldTextEditingController,
                        FocusNode fieldFocusNode,
                        VoidCallback onFieldSubmitted) {
                      updateTextAndPreserveSelection(
                          fieldTextEditingController, _idController.text);
                      return AutoSizeTextField(
                        controller: fieldTextEditingController,
                        focusNode: fieldFocusNode,
                        minFontSize: 18,
                        autocorrect: false,
                        enableSuggestions: isAndroid,
                        keyboardType: TextInputType.text,
                        onChanged: (String text) {
                          _idController.id = text;
                        },
                        style: TextStyle(
                          fontFamily: 'WorkSans',
                          fontWeight: FontWeight.bold,
                          fontSize: isMobile ? 21 : 30,
                          color: isMobile
                              ? Theme.of(context).colorScheme.onSurface
                              : MyTheme.idColor,
                        ),
                        decoration: InputDecoration(
                          labelText: isMobile ? null : translate('Remote ID'),
                          hintText: isMobile ? '输入设备 ID 或地址' : null,
                          hintStyle: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.normal),
                          // hintText: 'Enter your remote ID',
                          border: InputBorder.none,
                          helperStyle: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: MyTheme.darkGray,
                          ),
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            letterSpacing: 0.2,
                            color: MyTheme.darkGray,
                          ),
                        ),
                        inputFormatters: [IDTextInputFormatter()],
                        onSubmitted: (_) {
                          submit();
                        },
                      );
                    },
                    onSelected: (option) {
                      setState(() {
                        _idController.id = option.id;
                        FocusScope.of(context).unfocus();
                      });
                    },
                    optionsViewBuilder: (BuildContext context,
                        AutocompleteOnSelected<Peer> onSelected,
                        Iterable<Peer> options) {
                      options = _autocompleteOpts;
                      double maxHeight = options.length * 50;
                      if (options.length == 1) {
                        maxHeight = 52;
                      } else if (options.length == 3) {
                        maxHeight = 146;
                      } else if (options.length == 4) {
                        maxHeight = 193;
                      }
                      maxHeight = maxHeight.clamp(0, 200);
                      return Align(
                          alignment: Alignment.topLeft,
                          child: Container(
                              decoration: BoxDecoration(
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.3),
                                    blurRadius: 5,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                  borderRadius: BorderRadius.circular(5),
                                  child: Material(
                                      elevation: 4,
                                      child: ConstrainedBox(
                                          constraints: BoxConstraints(
                                            maxHeight: maxHeight,
                                            maxWidth: 320,
                                          ),
                                          child: _allPeersLoader
                                                      .peers.isEmpty &&
                                                  !_allPeersLoader.isPeersLoaded
                                              ? Container(
                                                  height: 80,
                                                  child: Center(
                                                      child:
                                                          CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  )))
                                              : ListView(
                                                  padding:
                                                      EdgeInsets.only(top: 5),
                                                  children: options
                                                      .map((peer) =>
                                                          AutocompletePeerTile(
                                                              onSelect: () =>
                                                                  onSelected(
                                                                      peer),
                                                              peer: peer))
                                                      .toList(),
                                                ))))));
                    },
                  ),
                ),
              ),
              Obx(() => Offstage(
                    offstage: _idEmpty.value,
                    child: IconButton(
                        onPressed: () {
                          setState(() {
                            _idController.clear();
                          });
                        },
                        icon: Icon(Icons.clear, color: MyTheme.darkGray)),
                  )),
              if (isMobile)
                Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: IconButton.filled(
                        style: IconButton.styleFrom(
                            backgroundColor:
                                Theme.of(context).colorScheme.primary,
                            foregroundColor:
                                Theme.of(context).colorScheme.onPrimary,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9))),
                        tooltip: translate('Connect'),
                        onPressed: submit,
                        icon: const Icon(Icons.arrow_forward)))
              else
                SizedBox(
                  width: 60,
                  height: 60,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_forward,
                        color: MyTheme.darkGray, size: 45),
                    onPressed: submit,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final child = Column(mainAxisSize: MainAxisSize.min, children: [
      if (isWebDesktop)
        getConnectionPageTitle(context, true)
            .marginOnly(bottom: 10, top: 15, left: 12),
      w
    ]);
    return Align(
        alignment: Alignment.topCenter,
        child: Container(constraints: kMobilePageConstraints, child: child));
  }

  @override
  void dispose() {
    _uniLinksSubscription?.cancel();
    _idController.dispose();
    _idFocusNode.removeListener(onFocusChanged);
    _allPeersLoader.clear();
    _peerRevision.dispose();
    _idFocusNode.dispose();
    _idEditingController.dispose();
    if (Get.isRegistered<IDTextEditingController>()) {
      Get.delete<IDTextEditingController>();
    }
    if (Get.isRegistered<TextEditingController>()) {
      Get.delete<TextEditingController>();
    }
    super.dispose();
  }
}

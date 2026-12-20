import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/pages/server_page.dart';
import 'package:flutter_hbb/mobile/pages/settings_page.dart';
import 'package:flutter_hbb/web/settings_page.dart';
import 'package:get/get.dart';
import '../../common.dart';
import '../../common/brand.dart';
import '../../common/widgets/chat_page.dart';
import '../../models/platform_model.dart';
import '../../models/state_model.dart';
import 'connection_page.dart';
import '../ui/theme.dart';

abstract class PageShape extends Widget {
  final String title = "";
  final Widget icon = Icon(null);
  final List<Widget> appBarActions = [];
}

class HomePage extends StatefulWidget {
  static final homeKey = GlobalKey<HomePageState>();

  HomePage() : super(key: homeKey);

  @override
  HomePageState createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  var _selectedIndex = 0;
  int get selectedIndex => _selectedIndex;
  final List<PageShape> _pages = [];
  int _chatPageTabIndex = -1;
  bool get isChatPageCurrentTab => isAndroid
      ? _selectedIndex == _chatPageTabIndex
      : false; // change this when ios have chat page

  void refreshPages() {
    setState(() {
      initPages();
    });
  }

  @override
  void initState() {
    super.initState();
    initPages();
  }

  void initPages() {
    _pages.clear();
    _chatPageTabIndex = -1;
    if (!bind.isIncomingOnly()) {
      _pages.add(ConnectionPage(
        appBarActions: [],
      ));
    }
    if (isAndroid && !bind.isOutgoingOnly()) {
      _chatPageTabIndex = _pages.length;
      _pages.addAll([ChatPage(type: ChatPageType.mobileMain), ServerPage()]);
    }
    _pages.add(SettingsPage());
  }

  void openChat() {
    if (_chatPageTabIndex < 0) return;
    setState(() => _selectedIndex = _chatPageTabIndex);
    gFFI.chatModel.hideChatIconOverlay();
    gFFI.chatModel.hideChatWindowOverlay();
    gFFI.chatModel.mobileClearClientUnread(gFFI.chatModel.currentKey.connId);
  }

  @override
  Widget build(BuildContext context) {
    final page = _pages[_selectedIndex];
    final theme = Theme.of(context);
    final bg = theme.scaffoldBackgroundColor;
    final ink = theme.colorScheme.onSurface;
    final tabs = _pages.where((p) => p is! ChatPage).toList();
    String label(PageShape p) => p is ConnectionPage
        ? '设备'
        : p is ServerPage
            ? '本机'
            : p.title;
    return WillPopScope(
        onWillPop: () async {
          if (_selectedIndex == 0) return true;
          setState(() => _selectedIndex = 0);
          return false;
        },
        child: Scaffold(
            backgroundColor: bg,
            appBar: AppBar(
                backgroundColor: bg,
                foregroundColor: ink,
                elevation: 0,
                scrolledUnderElevation: 0,
                toolbarHeight: 64,
                titleSpacing: isChatPageCurrentTab
                    ? null
                    : RdStyle.pageInset + RdStyle.contentInset,
                centerTitle: false,
                leading: isChatPageCurrentTab
                    ? BackButton(
                        onPressed: () => setState(() => _selectedIndex = 0))
                    : null,
                title: page is ConnectionPage
                    ? Row(children: [
                        Image.asset('assets/redesk_mark.png',
                            width: 36, height: 36),
                        const SizedBox(width: 10),
                        Text(kAppName,
                            style: TextStyle(
                                color: ink,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.7))
                      ])
                    : isChatPageCurrentTab
                        ? appTitle()
                        : Text(label(page),
                            style: TextStyle(
                                color: ink,
                                fontSize: 28,
                                fontWeight: FontWeight.w500)),
                actions: [
                  if (_chatPageTabIndex >= 0 && !isChatPageCurrentTab)
                    IconButton(
                        tooltip: translate('Chat'),
                        onPressed: openChat,
                        icon: _pages[_chatPageTabIndex].icon),
                  ...page.appBarActions
                ]),
            bottomNavigationBar: tabs.length < 2
                ? null
                : BottomNavigationBar(
                    key: navigationBarKey,
                    backgroundColor: bg,
                    elevation: 0,
                    selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
                    selectedFontSize: 12,
                    unselectedFontSize: 12,
                    selectedItemColor: theme.colorScheme.primary,
                    unselectedItemColor: theme.colorScheme.onSurfaceVariant,
                    type: BottomNavigationBarType.fixed,
                    currentIndex: isChatPageCurrentTab ? 0 : tabs.indexOf(page),
                    items: [
                      for (final p in tabs)
                        BottomNavigationBarItem(
                            activeIcon: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                                decoration: BoxDecoration(
                                    color: theme.colorScheme.primary.withOpacity(.14),
                                    borderRadius: RdStyle.controlRadius),
                                child: Icon(p is ConnectionPage
                                    ? Icons.desktop_windows_rounded
                                    : p is ServerPage
                                        ? Icons.smartphone_rounded
                                        : Icons.settings_rounded, size: 20)),
                            icon: Icon(p is ConnectionPage
                                ? Icons.desktop_windows_outlined
                                : p is ServerPage
                                    ? Icons.smartphone_outlined
                                    : Icons.settings_outlined),
                            label: label(p))
                    ],
                    onTap: (index) => setState(
                        () => _selectedIndex = _pages.indexOf(tabs[index]))),
            body: page));
  }

  Widget appTitle() {
    final currentUser = gFFI.chatModel.currentUser;
    final currentKey = gFFI.chatModel.currentKey;
    if (isChatPageCurrentTab &&
        currentUser != null &&
        currentKey.peerId.isNotEmpty) {
      final connected =
          gFFI.serverModel.clients.any((e) => e.id == currentKey.connId);
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Tooltip(
            message: currentKey.isOut
                ? translate('Outgoing connection')
                : translate('Incoming connection'),
            child: Icon(
              currentKey.isOut
                  ? Icons.call_made_rounded
                  : Icons.call_received_rounded,
            ),
          ),
          Expanded(
            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "${currentUser.firstName}   ${currentUser.id}",
                  ),
                  if (connected)
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color.fromARGB(255, 133, 246, 199)),
                    ).marginSymmetric(horizontal: 2),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return Text(kAppName);
  }
}

class WebHomePage extends StatelessWidget {
  final connectionPage =
      ConnectionPage(appBarActions: <Widget>[const WebSettingsPage()]);

  @override
  Widget build(BuildContext context) {
    stateGlobal.isInMainPage = true;
    handleUnilink(context);
    return Scaffold(
      // backgroundColor: MyTheme.grayBg,
      appBar: AppBar(
        centerTitle: true,
        title: Text('$kAppName (Preview)'),
        actions: connectionPage.appBarActions,
      ),
      body: connectionPage,
    );
  }

  handleUnilink(BuildContext context) {
    if (webInitialLink.isEmpty) {
      return;
    }
    final link = webInitialLink;
    webInitialLink = '';
    final splitter = ["/#/", "/#", "#/", "#"];
    var fakelink = '';
    for (var s in splitter) {
      if (link.contains(s)) {
        var list = link.split(s);
        if (list.length < 2 || list[1].isEmpty) {
          return;
        }
        list.removeAt(0);
        fakelink = "rustdesk://${list.join(s)}";
        break;
      }
    }
    if (fakelink.isEmpty) {
      return;
    }
    final uri = Uri.tryParse(fakelink);
    if (uri == null) {
      return;
    }
    final args = urlLinkToCmdArgs(uri);
    if (args == null || args.isEmpty) {
      return;
    }
    bool isFileTransfer = false;
    bool isViewCamera = false;
    bool isTerminal = false;
    String? id;
    String? password;
    var loginMethod = '';
    for (int i = 0; i < args.length; i++) {
      switch (args[i]) {
        case '--connect':
        case '--play':
          id = args[i + 1];
          i++;
          break;
        case '--file-transfer':
          isFileTransfer = true;
          id = args[i + 1];
          i++;
          break;
        case '--view-camera':
          isViewCamera = true;
          id = args[i + 1];
          i++;
          break;
        case '--terminal':
          isTerminal = true;
          id = args[i + 1];
          i++;
          break;
        case '--terminal-admin':
          setEnvTerminalAdmin();
          isTerminal = true;
          id = args[i + 1];
          i++;
          break;
        case '--password':
          password = args[i + 1];
          i++;
          break;
        case '--request-approval':
          loginMethod = 'request-approval';
          break;
        default:
          break;
      }
    }
    if (id != null) {
      connect(context, id,
          isFileTransfer: isFileTransfer,
          isViewCamera: isViewCamera,
          isTerminal: isTerminal,
          loginMethod: loginMethod,
          password: password);
    }
  }
}

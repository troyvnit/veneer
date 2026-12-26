import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoDynamicColor;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veneer/veneer.dart';

/// The Flutter replicas used where the native layer isn't available
/// (Android, iOS 15–25): same API, Flutter widgets, no platform calls.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    VeneerBridge.instance.debugReset();
    VeneerBridge.instance.debugIsSupportedOverride = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('veneer'),
      (call) async {
        calls.add(call);
        return null;
      },
    );
  });

  tearDown(() => VeneerBridge.instance.debugIsSupportedOverride = null);

  testWidgets('tab bar replica: tabs, badge, create-style trailing action, content padding', (tester) async {
    var selected = 0;
    var created = 0;
    late EdgeInsets contentPadding;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => NativeChromeScope(
            tabs: const [
              NativeTabItem(title: 'Chat', icon: NativeIcon.symbol('bubble.left')),
              NativeTabItem(title: 'Lab', icon: NativeIcon.icon(Icons.science), badge: '3'),
            ],
            trailingAction: NativeTabAction(
              icon: const NativeIcon.symbol('plus'),
              title: 'New',
              onPressed: () => created++,
            ),
            selectedIndex: selected,
            onTabSelected: (i) => setState(() => selected = i),
            child: Builder(
              builder: (context) {
                contentPadding = MediaQuery.paddingOf(context);
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('3'), findsOneWidget, reason: 'badge');
    expect(contentPadding.bottom, greaterThanOrEqualTo(61), reason: 'content scrolls under the floating bar');

    await tester.tap(find.text('Lab'));
    await tester.pumpAndSettle();
    expect(selected, 1);

    await tester.tap(find.bySemanticsLabel('New'));
    expect(created, 1);
    expect(selected, 1, reason: 'the create action does not change the selection');
    expect(calls, isEmpty, reason: 'no platform calls off iOS 26');
  });

  testWidgets('navigation bar replica: title, subtitle, buttons, top padding', (tester) async {
    var huddle = 0;
    late EdgeInsets contentPadding;
    await tester.pumpWidget(
      MaterialApp(
        home: NativeNavigationBar(
          leading: const NativeBarButton(icon: NativeIcon.symbol('chevron.left'), title: 'Back'),
          title: const NativeBarTitle(title: 'launch-crew', subtitle: '6 members', capsule: true),
          trailing: [
            NativeBarButton(icon: const NativeIcon.symbol('headphones'), title: 'Huddle', onPressed: () => huddle++),
          ],
          child: Builder(
            builder: (context) {
              contentPadding = MediaQuery.paddingOf(context);
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    expect(find.text('launch-crew'), findsOneWidget);
    expect(find.text('6 members'), findsOneWidget);
    expect(contentPadding.top, greaterThanOrEqualTo(44), reason: 'content starts below the floating bar');

    await tester.tap(find.bySemanticsLabel('Huddle'));
    expect(huddle, 1);
  });

  testWidgets('navigation bar replica: a capsule title without onPressed is not a button', (tester) async {
    final semantics = tester.ensureSemantics();
    Widget page({VoidCallback? onPressed}) => MaterialApp(
      home: NativeNavigationBar(
        title: NativeBarTitle(
          title: 'Assistant',
          icon: const NativeIcon.icon(Icons.auto_awesome),
          capsule: true,
          iconSize: 24,
          iconPadding: 8,
          iconBorderColor: const Color(0x0A000000),
          padding: const EdgeInsets.only(left: 2, right: 14),
          onPressed: onPressed,
        ),
        child: const SizedBox.expand(),
      ),
    );

    await tester.pumpWidget(page());
    expect(tester.getSemantics(find.text('Assistant')), isNot(matchesSemantics(isButton: true)));
    final circle = find.ancestor(of: find.byType(NativeIconView), matching: find.byType(Container)).first;
    expect(tester.getSize(circle), const Size(40, 40));

    await tester.pumpWidget(page(onPressed: () {}));
    expect(find.bySemanticsLabel('Assistant'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Assistant')),
      matchesSemantics(isButton: true, hasTapAction: true, label: 'Assistant'),
    );
    semantics.dispose();
  });

  testWidgets('navigation bar replica: a capsule title keeps iconSpacing between its icon and title', (tester) async {
    Widget page({double? iconSpacing}) => MaterialApp(
      home: NativeNavigationBar(
        title: NativeBarTitle(
          title: 'Assistant',
          icon: const NativeIcon.icon(Icons.auto_awesome),
          capsule: true,
          iconSize: 24,
          iconSpacing: iconSpacing,
        ),
        child: const SizedBox.expand(),
      ),
    );
    double gap() => tester.getTopLeft(find.text('Assistant')).dx - tester.getTopRight(find.byType(NativeIconView)).dx;

    await tester.pumpWidget(page());
    expect(gap(), 10);

    await tester.pumpWidget(page(iconSpacing: 8));
    expect(gap(), 8);
  });

  testWidgets('navigation bar replica: a long centred title stays on the bar centre with only a leading button', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NativeNavigationBar(
          leading: const NativeBarButton(icon: NativeIcon.symbol('xmark'), title: 'Close'),
          title: const NativeBarTitle(
            title: 'Gutters, wall repair, window pane, siding and the back deck railing',
            subtitle: 'QTE-10176',
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    final barCentre = tester.getCenter(find.byType(NativeNavigationBar)).dx;
    final title = find.textContaining('Gutters');
    final subtitle = find.text('QTE-10176');
    expect(tester.getCenter(title).dx, moreOrLessEquals(barCentre, epsilon: 0.5));
    expect(tester.getCenter(subtitle).dx, moreOrLessEquals(barCentre, epsilon: 0.5));
    expect(
      tester.getTopLeft(title).dx,
      greaterThanOrEqualTo(tester.getTopRight(find.bySemanticsLabel('Close')).dx),
      reason: 'clear of the leading button',
    );
  });

  testWidgets('navigation bar replica: a titled button shows its icon and title in a capsule', (tester) async {
    var archived = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: NativeNavigationBar(
          trailing: [
            NativeBarButton(
              icon: const NativeIcon.icon(Icons.archive_outlined),
              title: 'Archived',
              showsTitle: true,
              titleStyle: const TextStyle(fontWeight: FontWeight.w500),
              onPressed: () => archived++,
            ),
          ],
          child: const SizedBox.expand(),
        ),
      ),
    );
    final title = find.text('Archived');
    expect(title, findsOneWidget);
    expect(tester.widget<Text>(title).style?.fontWeight, FontWeight.w500);
    expect(tester.getSize(find.bySemanticsLabel('Archived')).width, greaterThan(44));

    await tester.tap(find.bySemanticsLabel('Archived'));
    expect(archived, 1);
  });

  testWidgets('navigation bar replica: a lone text button is a capsule hugging its label, tinted when prominent', (
    tester,
  ) async {
    var uploads = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: NativeNavigationBar(
          trailing: [NativeBarButton(title: 'Upload', prominent: true, tint: Colors.green, onPressed: () => uploads++)],
          child: const SizedBox.expand(),
        ),
      ),
    );
    final button = find.bySemanticsLabel('Upload');
    final label = tester.getSize(find.text('Upload')).width;
    expect(tester.getSize(button).width, greaterThan(label), reason: 'the capsule fits the whole label');
    expect(tester.getSize(button).width, greaterThan(44));
    expect(tester.widget<Text>(find.text('Upload')).style?.color, const Color(0xFFFFFFFF));
    final decoration = tester
        .widgetList<Container>(find.ancestor(of: find.text('Upload'), matching: find.byType(Container)))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .first;
    expect(decoration.color, Colors.green);

    await tester.tap(button);
    expect(uploads, 1);
  });

  test('a sheet request in the fallback calls the app handler directly', () async {
    NativeSheet.setRequestHandler((name, arguments) async => '$name:$arguments');
    addTearDown(() => NativeSheet.setRequestHandler(null));

    expect(await NativeSheet.request('token', 1), 'token:1');
    expect(calls.where((call) => call.method == 'sheetRequest'), isEmpty);
  });

  testWidgets('composer replica: same controller drives text, focus and send', (tester) async {
    final controller = NativeComposerController();
    final sent = <String>[];
    Widget app({double keyboard = 0}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(400, 800),
          viewInsets: EdgeInsets.only(bottom: keyboard),
        ),
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          body: NativeComposer(
            controller: controller,
            placeholder: 'Message launch-crew',
            onSend: sent.add,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );

    await tester.pumpWidget(app());
    expect(find.text('Message launch-crew'), findsOneWidget);

    controller.focus();
    await tester.pump();
    expect(controller.hasFocus, isTrue);

    controller.text = 'hello';
    await tester.pump();
    expect(find.text('hello'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'from the replica');
    expect(controller.text, 'from the replica');

    // Expanded (focused with the keyboard up): send is live.
    await tester.pumpWidget(app(keyboard: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pump();
    expect(sent, ['from the replica']);
    expect(controller.text, isEmpty, reason: 'clearOnSend');

    controller.unfocus();
    await tester.pump();
    expect(controller.hasFocus, isFalse);
    expect(calls, isEmpty);
  });

  testWidgets('composer replica on a computer: Send without an on-screen keyboard, and Return sends', (tester) async {
    final controller = NativeComposerController();
    final sent = <String>[];
    Widget app({bool returnSends = true}) => MaterialApp(
      home: Scaffold(
        body: NativeComposer(
          controller: controller,
          returnSends: returnSends,
          onSend: sent.add,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpWidget(app());
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'clicked');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(sent, ['clicked']);
    expect(controller.hasFocus, isTrue, reason: 'ready for the next message');

    await tester.enterText(find.byType(TextField), 'typed');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(sent, ['clicked'], reason: 'Shift-Return is a new line');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent, ['clicked', 'typed']);

    // An input method still working on the word.
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'chaof',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 0, end: 5),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent, hasLength(2));

    await tester.pumpWidget(app(returnSends: false));
    await tester.enterText(find.byType(TextField), 'an article');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent, hasLength(2));
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('composer replica with a keyboard attached: Send shows with the first letter', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NativeComposer(onSend: sent.add, child: const SizedBox.expand()),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Send').hitTestable(), findsNothing);
    await tester.enterText(find.byType(TextField), 'hi');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(sent, ['hi']);
    expect(find.bySemanticsLabel('Send').hitTestable(), findsNothing);
  });

  testWidgets("a replica's text field has none of the app's own borders", (tester) async {
    const mine = OutlineInputBorder();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          inputDecorationTheme: const InputDecorationTheme(filled: true, enabledBorder: mine, focusedBorder: mine),
        ),
        home: const Scaffold(body: NativeComposer(child: SizedBox.expand())),
      ),
    );
    final decoration = tester.widget<InputDecorator>(find.byType(InputDecorator)).decoration;
    expect([decoration.enabledBorder, decoration.focusedBorder], everyElement(InputBorder.none));
    expect(decoration.filled, isFalse);
  });

  testWidgets('prompt composer replica: many attachments scroll inside the composer', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800), padding: EdgeInsets.only(bottom: 34)),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: NativePromptComposer(
              attachments: [
                for (var i = 0; i < 12; i++)
                  NativeComposerAttachment(id: '$i', thumbnail: const NativeIcon.symbol('photo')),
              ],
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final strip = find.byType(ListView);
    expect(tester.widget<ListView>(strip).clipBehavior, Clip.hardEdge);
    final capsule = tester.getRect(find.byType(AnimatedContainer).first);
    final stripRect = tester.getRect(strip);
    expect(stripRect.left, greaterThanOrEqualTo(capsule.left));
    expect(stripRect.right, lessThanOrEqualTo(capsule.right));
  });

  testWidgets('prompt composer replica: a reply card sits across the top and dismisses', (tester) async {
    var dismissed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800), padding: EdgeInsets.only(bottom: 34)),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: NativePromptComposer(
              reply: NativeComposerReply(
                title: 'Reply to Sam',
                subtitle: 'Door lock code',
                dismissLabel: 'Cancel reply',
                onDismiss: () => dismissed++,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final capsule = tester.getRect(find.byType(AnimatedContainer).first);
    expect(capsule.height, greaterThan(48), reason: 'a reply makes the composer a card');
    final title = tester.getRect(find.text('Reply to Sam'));
    expect(title.top - capsule.top, moreOrLessEquals(16, epsilon: 1), reason: 'inset 8, padded 8');
    expect(find.text('Door lock code'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Cancel reply'));
    expect(dismissed, 1);
  });

  testWidgets('prompt composer replica: suggestions sit above the composer and are picked', (tester) async {
    final picked = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800), padding: EdgeInsets.only(bottom: 34)),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: NativePromptComposer(
              suggestions: NativeComposerSuggestions(
                items: [
                  NativeComposerSuggestion(
                    title: 'Sam Lee',
                    subtitle: 'Technician',
                    onSelected: () => picked.add('Sam'),
                  ),
                  NativeComposerSuggestion(
                    title: 'Ana Ruiz',
                    detail: 'Not in channel',
                    onSelected: () => picked.add('Ana'),
                  ),
                ],
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final capsule = tester.getRect(find.byType(AnimatedContainer).first);
    final sam = tester.getRect(find.text('Sam Lee'));
    final ana = tester.getRect(find.text('Ana Ruiz'));
    expect(ana.bottom, lessThan(capsule.top - 8), reason: 'the list sits 8 pt above the composer');
    expect(sam.top, lessThan(ana.top));
    expect(find.text('Technician'), findsOneWidget);
    expect(find.text('Not in channel'), findsOneWidget);

    await tester.tap(find.text('Ana Ruiz'));
    expect(picked, ['Ana']);
  });

  testWidgets('prompt composer replica: unfocused, attachments fold into a count pill', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800), padding: EdgeInsets.only(bottom: 34)),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: NativePromptComposer(
              leading: const NativeComposerButton(icon: NativeIcon.symbol('plus'), title: 'Add'),
              attachmentSummary: const NativeComposerAttachmentSummary(),
              attachments: const [
                NativeComposerAttachment(id: 'a', title: 'plan.pdf'),
                NativeComposerAttachment(id: 'b', title: 'site.jpg'),
              ],
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    double capsuleHeight() => tester.getSize(find.byType(AnimatedContainer).first).height;
    expect(capsuleHeight(), 48, reason: 'one row while unfocused');
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('2 attachments'));
    await tester.pumpAndSettle();
    expect(capsuleHeight(), greaterThan(48), reason: 'focused, the attachments show again');
    expect(find.text('plan.pdf'), findsOneWidget);
  });

  testWidgets('prompt composer replica: an audio attachment is a full-width clip row', (tester) async {
    var toggled = 0;
    var removed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800), padding: EdgeInsets.only(bottom: 34)),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: NativePromptComposer(
              attachments: [
                NativeComposerAttachment(
                  id: 'clip',
                  onTap: () => toggled++,
                  onRemove: () => removed++,
                  audio: const NativeComposerAudio(waveform: [0.4, 0.9, 0.2], progress: 0.3, duration: '0:10'),
                ),
              ],
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final capsule = tester.getRect(find.byType(AnimatedContainer).first);
    final row = tester.getRect(find.ancestor(of: find.text('0:10'), matching: find.byType(Container)).first);
    expect(row.height, 56);
    expect(row.left - capsule.left, moreOrLessEquals(8, epsilon: 0.5), reason: 'inside the hairline border');
    expect(row.top - capsule.top, moreOrLessEquals(8, epsilon: 0.5));
    expect(capsule.right - row.right, moreOrLessEquals(8, epsilon: 0.5));
    expect(find.text('0:10'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Play'));
    expect(toggled, 1);
    await tester.tap(find.bySemanticsLabel('Remove'));
    expect(removed, 1);
  });

  testWidgets('prompt composer replica: voice button becomes send, side actions, attachments', (tester) async {
    final controller = NativeComposerController();
    final sent = <String>[];
    var voice = 0;
    var ended = 0;
    var removed = 0;
    var tapped = 0;
    Widget app({bool side = false, bool attached = false}) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(size: Size(400, 800), padding: EdgeInsets.only(bottom: 34)),
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          body: NativePromptComposer(
            controller: controller,
            placeholder: 'Ask anything',
            leading: const NativeComposerButton(icon: NativeIcon.symbol('plus'), title: 'Add'),
            actions: const [NativeComposerButton(icon: NativeIcon.symbol('mic'), title: 'Dictate')],
            primaryAction: NativeComposerButton(
              icon: const NativeIcon.symbol('waveform'),
              title: 'Voice mode',
              onPressed: () => voice++,
            ),
            sideActions: [
              NativeComposerButton(
                icon: const NativeIcon.symbol('xmark'),
                title: 'End',
                prominent: true,
                onPressed: () => ended++,
              ),
            ],
            showSideActions: side,
            attachments: [
              if (attached)
                NativeComposerAttachment(
                  id: 'f',
                  title: 'trip-plan.pdf',
                  subtitle: 'PDF',
                  thumbnail: const NativeIcon.symbol('doc.fill'),
                  onRemove: () => removed++,
                  onTap: () => tapped++,
                ),
            ],
            onSend: sent.add,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );

    await tester.pumpWidget(app());
    expect(find.text('Ask anything'), findsOneWidget);
    final idleHeight = tester.getSize(find.byType(AnimatedContainer).first).height;
    expect(idleHeight, 48);

    await tester.tap(find.bySemanticsLabel('Voice mode'));
    expect(voice, 1);

    await tester.pumpWidget(app(side: true));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('End'));
    expect(ended, 1);

    await tester.pumpWidget(app());
    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Send'), findsOneWidget, reason: 'the voice button turned into send');
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(sent, ['hello']);

    // A line break or an attachment switches to the taller multi-line layout.
    await tester.enterText(find.byType(TextField), 'one\ntwo');
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AnimatedContainer).first).height, greaterThan(idleHeight));

    await tester.pumpWidget(app(attached: true));
    await tester.pumpAndSettle();
    expect(find.text('trip-plan.pdf'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('trip-plan.pdf, PDF'));
    expect(tapped, 1);
    expect(removed, 0, reason: 'a tap on the attachment is not a remove');
    await tester.tap(find.bySemanticsLabel('Remove'));
    expect(removed, 1);
    expect(tapped, 1, reason: 'the remove button stays on top of the tap area');
    expect(calls, isEmpty);
  });

  testWidgets('prompt composer replica: leading side action sits before the capsule until focused', (tester) async {
    var home = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800), padding: EdgeInsets.only(bottom: 34)),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: NativePromptComposer(
              placeholder: 'Ask anything',
              leadingSideAction: NativeComposerButton(
                icon: const NativeIcon.symbol('house'),
                title: 'Home',
                onPressed: () => home++,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    final capsule = find.byType(AnimatedContainer).first;
    final idleWidth = tester.getSize(capsule).width;
    expect(tester.getTopLeft(capsule).dx, greaterThan(tester.getTopRight(find.bySemanticsLabel('Home')).dx));

    await tester.tap(find.bySemanticsLabel('Home'));
    expect(home, 1);

    await tester.showKeyboard(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(tester.getSize(capsule).width, greaterThan(idleWidth), reason: 'typing gets the full width');
    await tester.tap(find.bySemanticsLabel('Home'), warnIfMissed: false);
    expect(home, 1, reason: 'hidden while focused');
  });

  testWidgets('native sheet: detents, drag to the next detent, drag down to dismiss', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    final detents = <NativeSheetDetent>[];
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: const Scaffold(body: SizedBox.expand()),
      ),
    );
    showNativeSheet<void>(
      context: navigator.currentContext!,
      detents: const [NativeSheetDetent.medium, NativeSheetDetent.large],
      onDetentChanged: detents.add,
      builder: (context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: NativeNavigationBar(
          leading: NativeBarButton(
            icon: const NativeIcon.symbol('xmark'),
            title: 'Close',
            onPressed: () => closed = true,
          ),
          title: const NativeBarTitle(title: 'Sheet'),
          child: const Center(child: Text('content')),
        ),
      ),
    ).then((_) => closed = true);
    await tester.pumpAndSettle();
    expect(find.text('Sheet'), findsOneWidget);

    final screen = tester.getSize(find.byType(Navigator)).height;
    double sheetTop() => tester.getTopLeft(find.text('Sheet')).dy;
    final mediumTop = sheetTop();
    expect(mediumTop, greaterThan(screen * 0.4), reason: 'opens at the first detent, medium');

    // Drag up past halfway: settles at large.
    await tester.drag(find.text('content'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(sheetTop(), lessThan(mediumTop - 200));
    expect(detents, [NativeSheetDetent.large]);

    // Drag all the way down: dismissed.
    await tester.drag(find.text('content'), Offset(0, screen));
    await tester.pumpAndSettle();
    expect(find.text('Sheet'), findsNothing);
    expect(closed, isTrue);
  });

  testWidgets('glass shape replica with a menu opens the menu replica', (tester) async {
    var picked = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: GlassShape(
            width: 44,
            height: 44,
            icon: const NativeIcon.symbol('ellipsis'),
            label: 'More',
            menu: [
              NativeMenuItem(title: 'Share', onSelected: () => picked = 'share'),
              NativeMenuItem(title: 'Delete', destructive: true, onSelected: () => picked = 'delete'),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byType(GlassShape));
    await tester.pumpAndSettle();
    expect(find.text('Share'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(picked, 'delete');
  });

  testWidgets('menu anchor replica: a tap on the child opens the menu, with checkmark, subtitle and dimmed rows', (
    tester,
  ) async {
    var picked = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: NativeMenuAnchor(
            items: [
              NativeMenuItem(title: 'Complete', checked: true, onSelected: () => picked = 'complete'),
              NativeMenuItem(title: 'Follow up', subtitle: 'Needs another visit', onSelected: () => picked = 'follow'),
              NativeMenuItem(title: 'Upload', enabled: false, onSelected: () => picked = 'upload'),
            ],
            child: const Text('Status'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Status'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('Needs another visit'), findsOneWidget);

    await tester.tap(find.text('Upload'));
    await tester.pumpAndSettle();
    expect(picked, isEmpty, reason: 'a disabled row cannot be picked');
    expect(find.text('Follow up'), findsOneWidget, reason: 'the menu stays open');

    await tester.tap(find.text('Follow up'));
    await tester.pumpAndSettle();
    expect(picked, 'follow');
    expect(find.text('Complete'), findsNothing);
  });

  testWidgets('menu anchor replica heads the menu with its title', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: NativeMenuAnchor(
            title: 'Uploaded by',
            items: [NativeMenuItem(title: 'Kat', onSelected: () {})],
            child: const Text('Uploader'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Uploader'));
    await tester.pumpAndSettle();
    expect(find.text('Uploaded by'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Uploaded by')).dy, lessThan(tester.getTopLeft(find.text('Kat')).dy));
  });

  testWidgets('menu anchor with no items leaves the child its own taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: NativeMenuAnchor(
            items: const [],
            child: GestureDetector(onTap: () => taps++, child: const Text('Status')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Status'));
    expect(taps, 1);
  });

  testWidgets('glass shape replica: label, icon and tap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: GlassShape(
            width: 160,
            height: 48,
            icon: const NativeIcon.symbol('star.fill'),
            label: 'Star',
            onTap: () => taps++,
          ),
        ),
      ),
    );
    expect(find.text('Star'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget, reason: 'SF Symbol mapped to Material');
    expect(tester.getSize(find.byType(GlassShape)), const Size(160, 48));
    await tester.tap(find.text('Star'));
    expect(taps, 1);
  });

  for (final large in [false, true]) {
    testWidgets('native sheet safe area (${large ? 'large' : 'floating'}): '
        'grabber on top, home indicator and keyboard less the sheet inset', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(tester.view.reset);

      late MediaQueryData inside;
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            NativeSheetRoute<void>(
              detents: [large ? NativeSheetDetent.large : const NativeSheetDetent.height(300)],
              builder: (context) {
                inside = MediaQuery.of(context);
                return const SizedBox.expand();
              },
            ),
          );
      await tester.pumpAndSettle();

      final inset = large ? 0.0 : 8.0;
      expect(inside.padding.top, 6);
      expect(inside.padding.bottom, 34 - inset);
      expect(inside.viewPadding.bottom, 34 - inset);

      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pumpAndSettle();
      final keyboardInset = large ? 0.0 : 8.0;
      expect(inside.viewInsets.bottom, 336 - keyboardInset);
    });
  }

  testWidgets('a rising keyboard never squeezes a collapsed sheet below its content', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);

    const collapsed = 300.0;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          NativeSheetRoute<void>(
            detents: const [NativeSheetDetent.height(collapsed), NativeSheetDetent.large],
            builder: (context) => Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: const Column(
                children: [
                  Expanded(child: SizedBox.expand()),
                  SizedBox(key: Key('bar'), height: 120),
                ],
              ),
            ),
          ),
        );
    await tester.pumpAndSettle();

    double sheetHeight() =>
        tester.getBottomLeft(find.byKey(const Key('bar'))).dy - tester.getTopLeft(find.byType(Column)).dy;
    final before = sheetHeight();
    for (var keyboard = 0.0; keyboard <= 336; keyboard += 28) {
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
      expect(sheetHeight(), greaterThanOrEqualTo(before - 0.5));
    }
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(Column)).dy, lessThan(80));
  });

  for (final large in [true, false]) {
    testWidgets('status bar over a ${large ? 'large' : 'floating'} sheet', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            NativeSheetRoute<void>(
              detents: [large ? NativeSheetDetent.large : const NativeSheetDetent.height(300)],
              builder: (context) => const SizedBox.expand(),
            ),
          );
      await tester.pumpAndSettle();

      final regions = tester
          .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>))
          .where((r) => r.value.statusBarIconBrightness == Brightness.light);
      expect(regions, large ? isNotEmpty : isEmpty);
    });
  }

  testWidgets('dragging a sheet across the status bar switch keeps its content and settles', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);

    var mounts = 0;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          NativeSheetRoute<void>(
            detents: const [NativeSheetDetent.height(300), NativeSheetDetent.large],
            initialDetent: NativeSheetDetent.large,
            builder: (context) => _MountCounter(onMount: () => mounts++),
          ),
        );
    await tester.pumpAndSettle();
    expect(mounts, 1);

    await tester.drag(find.byType(_MountCounter), const Offset(0, 420));
    await tester.pumpAndSettle();

    expect(mounts, 1);
    expect(tester.getTopLeft(find.byType(_MountCounter)).dy, greaterThan(852 - 300 - 30));
    final light = tester
        .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>))
        .where((r) => r.value.statusBarIconBrightness == Brightness.light);
    expect(light, isEmpty);
  });

  for (final chosen in [true, false]) {
    testWidgets('a floating sheet is ${chosen ? 'solid in its chosen colour' : 'translucent by default'}', (
      tester,
    ) async {
      const colour = Color(0xFFF7F7F8);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            NativeSheetRoute<void>(
              detents: const [NativeSheetDetent.height(300)],
              backgroundColor: chosen ? colour : null,
              builder: (context) => const SizedBox.expand(),
            ),
          );
      await tester.pumpAndSettle();

      final surfaces = tester
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .map((b) => b.color)
          .where((c) => c.a > 0.5 && (c.r > 0.9));
      expect(surfaces, chosen ? contains(colour) : isNot(contains(colour)));
      if (!chosen) expect(surfaces.any((c) => c.a < 1), isTrue);
      expect(find.byWidgetPredicate((w) => w is BackdropFilter && w.enabled), chosen ? findsNothing : findsOneWidget);
    });
  }

  testWidgets('a dynamic sheet colour follows the theme while the sheet is open', (tester) async {
    const light = Color(0xFFFFFFFF);
    const dark = Color(0xFF1B1B1D);
    Widget app(ThemeMode mode) => MaterialApp(
      theme: ThemeData(brightness: Brightness.light),
      darkTheme: ThemeData(brightness: Brightness.dark),
      themeMode: mode,
      home: const Scaffold(body: Text('page')),
    );
    await tester.pumpWidget(app(ThemeMode.dark));
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          NativeSheetRoute<void>(
            detents: const [NativeSheetDetent.height(300)],
            backgroundColor: const CupertinoDynamicColor.withBrightness(color: light, darkColor: dark),
            builder: (context) => const SizedBox.expand(),
          ),
        );
    await tester.pumpAndSettle();
    Iterable<Color> surfaces() => tester.widgetList<ColoredBox>(find.byType(ColoredBox)).map((b) => b.color);
    expect(surfaces(), contains(dark));

    await tester.pumpWidget(app(ThemeMode.light));
    await tester.pumpAndSettle();
    expect(surfaces(), contains(light));
    expect(surfaces(), isNot(contains(dark)));
  });

  testWidgets('a content-sized sheet follows its content as it grows', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);

    var extent = 120.0;
    late StateSetter grow;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          NativeSheetRoute<void>(
            detents: const [NativeSheetDetent.content()],
            builder: (context) => StatefulBuilder(
              builder: (context, setState) {
                grow = setState;
                return SizedBox(key: const Key('content'), height: extent);
              },
            ),
          ),
        );
    await tester.pumpAndSettle();
    double top() => tester.getTopLeft(find.byKey(const Key('content'))).dy;
    final before = top();

    grow(() => extent = 320);
    await tester.pumpAndSettle();
    expect(top(), lessThan(before - 150));
  });

  testWidgets('a sheet under another sheet steps back behind it and returns', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      NativeSheetRoute<void>(showGrabber: true, builder: (context) => const SizedBox.expand(key: Key('back'))),
    );
    await tester.pumpAndSettle();
    final alone = tester.getRect(find.byKey(const Key('back')));
    double grabberOpacity() => tester.widgetList<Opacity>(find.byType(Opacity)).first.opacity;
    expect(grabberOpacity(), 1);

    navigator.push(
      NativeSheetRoute<void>(
        detents: const [NativeSheetDetent.content()],
        builder: (context) => const SizedBox(key: Key('front'), height: 700),
      ),
    );
    await tester.pumpAndSettle();
    final behind = tester.getRect(find.byKey(const Key('back')));
    expect(behind.top, moreOrLessEquals(alone.top));
    expect(behind.width, moreOrLessEquals(alone.width * 0.91));
    expect(grabberOpacity(), 0);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const Key('back'))), alone);
    expect(grabberOpacity(), 1);
  });

  testWidgets('a large sheet meets the status bar, and one over it stops 10pt lower', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(NativeSheetRoute<void>(builder: (context) => const SizedBox.expand(key: Key('first'))));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const Key('first'))).top, 59);

    navigator.push(NativeSheetRoute<void>(builder: (context) => const SizedBox.expand(key: Key('second'))));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const Key('second'))).top, 69);
    expect(tester.getRect(find.byKey(const Key('first'))).top, moreOrLessEquals(59));
  });

  testWidgets('the replica bar fades its content only once scrolled under it', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: NativeNavigationBar(
          title: const NativeBarTitle(title: 'Page'),
          child: ListView(
            controller: controller,
            children: [for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('row $i'))],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    double fade() => tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;
    expect(fade(), 0);

    controller.jumpTo(200);
    await tester.pumpAndSettle();
    expect(fade(), 1);

    controller.jumpTo(0);
    await tester.pumpAndSettle();
    expect(fade(), 0);
  });

  testWidgets('prompt composer replica: caret, replaceRange and highlighted mentions', (tester) async {
    final controller = NativeComposerController();
    const tint = Color(0xFF5B5BD6);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: NativePromptComposer(
            controller: controller,
            tintColor: tint,
            highlights: const ['@Kat QA', '@Kat QA Technician'],
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Hi @ka');
    await tester.pump();
    expect(controller.text, 'Hi @ka');
    expect(controller.selection.baseOffset, 6);

    controller.replaceRange(3, 6, '@Kat QA Technician ');
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'Hi @Kat QA Technician ');
    expect(field.controller!.selection, const TextSelection.collapsed(offset: 22));

    final span = field.controller!.buildTextSpan(context: tester.element(find.byType(TextField)), withComposing: false);
    final tinted = span.children!.whereType<TextSpan>().where((c) => c.style?.color == tint).map((c) => c.text);
    expect(tinted, ['@Kat QA Technician'], reason: 'the longer mention wins over the one inside it');
  });

  testWidgets('composer replica draws colour-presentation emoji in the emoji font', (tester) async {
    final controller = NativeComposerController();
    const tint = Color(0xFF5B5BD6);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: NativePromptComposer(
            controller: controller,
            tintColor: tint,
            highlights: const ['@Kat'],
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'I ❤️ @Kat ❤️‍🔥 and ❤');
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    final context = tester.element(find.byType(TextField));
    Map<String, TextStyle?> styles(bool withComposing) => {
      for (final child
          in field.controller!.buildTextSpan(context: context, withComposing: withComposing).children!.cast<TextSpan>())
        child.text!: child.style,
    };

    final plain = styles(false);
    expect(plain['❤️']?.fontFamily, isNotNull);
    expect(plain['❤️‍🔥']?.fontFamily, plain['❤️']?.fontFamily);
    expect(plain['@Kat']?.color, tint);
    expect(plain[' and ❤']?.fontFamily, isNull, reason: 'no U+FE0F, text presentation stays');

    field.controller!.value = field.controller!.value.copyWith(composing: const TextRange(start: 0, end: 1));
    final composing = styles(true);
    expect(composing['I']?.decoration, TextDecoration.underline);
    expect(composing['❤️']?.fontFamily, isNotNull);
  });

  testWidgets('a style\'s shadows replace the default under fallback surfaces', (tester) async {
    const shadows = [BoxShadow(color: Color(0x14000000), offset: Offset(0, 8), blurRadius: 16, spreadRadius: -4)];
    final style = VeneerFallbackStyle.iosLight.copyWith(shadows: shadows);
    expect(style.surfaceDecoration().boxShadow, shadows);
    expect(VeneerFallbackStyle.iosLight.surfaceDecoration().boxShadow!.single.blurRadius, 24);
    expect(style.lerp(style, 0.5).shadow.single.blurRadius, 16);
  });

  test('isSupported needs iOS 26: the test host is not', () {
    VeneerBridge.instance.debugIsSupportedOverride = null;
    expect(Veneer.isSupported, isFalse);
  });

  testWidgets('context menu replica opens on long press', (tester) async {
    var picked = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: NativeContextMenu(
            items: [NativeMenuItem(title: 'Copy', onSelected: () => picked = true)],
            child: const SizedBox(width: 200, height: 60, child: Text('bubble')),
          ),
        ),
      ),
    );
    await tester.longPress(find.text('bubble'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(picked, isTrue);
    expect(calls, isEmpty);
  });

  testWidgets('prompt composer replica rests above a system navigation bar with bar margins', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);

    Future<Rect> capsuleWith(double systemBottom, {double? idleInset}) async {
      tester.view.padding = FakeViewPadding(bottom: systemBottom);
      tester.view.viewPadding = FakeViewPadding(bottom: systemBottom);
      await tester.pumpWidget(
        MaterialApp(
          home: NativePromptComposer(idleInset: idleInset, child: const SizedBox.expand()),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getRect(find.byType(AnimatedContainer).first);
    }

    final overButtons = await capsuleWith(48);
    expect(overButtons.bottom, 800 - 52);
    expect(overButtons.left, 20);
    expect(overButtons.right, 400 - 20);

    final overIndicator = await capsuleWith(34);
    expect(overIndicator.bottom, 800 - 38);
    expect(overIndicator.left, 38);

    final explicit = await capsuleWith(48, idleInset: 21);
    expect(explicit.bottom, 800 - 21);
    expect(explicit.left, 21);
  });

  testWidgets('voice recording on the replica reports it is unavailable', (tester) async {
    final controller = NativeComposerController();
    NativeVoiceRecordingFailure? failure;
    await tester.pumpWidget(
      MaterialApp(
        home: NativePromptComposer(
          controller: controller,
          onVoiceRecordingFailed: (reason) => failure = reason,
          child: const SizedBox.expand(),
        ),
      ),
    );
    controller.startVoiceRecording();
    expect(failure, NativeVoiceRecordingFailure.unavailable);
    expect(controller.isRecording, isFalse);
  });

  testWidgets('a sheet entering full screen keeps its content, fills the screen and stops dragging', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
    var mounts = 0;
    late double safeTop;
    Object? result = 'open';
    unawaited(
      showNativeSheet<Object?>(
        context: tester.element(find.text('page')),
        detents: const [NativeSheetDetent.medium, NativeSheetDetent.large],
        builder: (context) {
          safeTop = MediaQuery.paddingOf(context).top;
          return _MountCounter(key: const Key('content'), onMount: () => mounts++);
        },
      ).then((r) => result = r),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const Key('content'))).top, greaterThan(300));

    await NativeSheet.enterFullScreen(tester.element(find.byKey(const Key('content'))));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const Key('content'))), const Rect.fromLTWH(0, 0, 393, 852));
    expect(safeTop, 59);
    expect(mounts, 1);

    await tester.dragFrom(const Offset(200, 400), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(result, 'open');
    expect(tester.getRect(find.byKey(const Key('content'))).top, 0);

    await NativeSheet.close(tester.element(find.byKey(const Key('content'))), 'left');
    await tester.pumpAndSettle();
    expect(result, 'left');
    expect(find.byKey(const Key('content')), findsNothing);
  });

  testWidgets('a sheet asked to expand rests at its largest detent', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
    final detents = <NativeSheetDetent>[];
    unawaited(
      showNativeSheet<Object?>(
        context: tester.element(find.text('page')),
        detents: const [NativeSheetDetent.medium, NativeSheetDetent.large],
        onDetentChanged: detents.add,
        builder: (context) => const SizedBox.expand(key: Key('content')),
      ),
    );
    await tester.pumpAndSettle();
    final medium = tester.getRect(find.byKey(const Key('content'))).top;
    expect(medium, greaterThan(300));

    await NativeSheet.expand(tester.element(find.byKey(const Key('content'))));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const Key('content'))).top, lessThan(medium - 300));
    expect(detents, [NativeSheetDetent.large]);

    await NativeSheet.expand(tester.element(find.byKey(const Key('content'))));
    await tester.pumpAndSettle();
    expect(detents, [NativeSheetDetent.large]);
  });

  testWidgets('a full-screen sheet comes up filling the screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
    unawaited(
      showNativeSheet<void>(
        context: tester.element(find.text('page')),
        fullScreen: true,
        builder: (context) => const SizedBox.expand(key: Key('call')),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const Key('call'))), const Rect.fromLTWH(0, 0, 393, 852));
  });

  testWidgets('inside a native sheet engine, entering full screen asks the native side', (tester) async {
    VeneerBridge.instance.isSheetEngine = true;
    addTearDown(() => VeneerBridge.instance.isSheetEngine = false);
    await tester.pumpWidget(const MaterialApp(home: Text('sheet')));
    await NativeSheet.enterFullScreen(tester.element(find.text('sheet')));
    expect(calls.map((c) => c.method), contains('fullScreenSheet'));
  });

  test('a closed native sheet answers once its closing handler has finished', () async {
    final cleanup = Completer<void>();
    var replied = false;
    NativeSheet.setClosingHandler(() => cleanup.future);
    addTearDown(() => NativeSheet.setClosingHandler(null));

    final reply = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
      'veneer',
      const StandardMethodCodec().encodeMethodCall(const MethodCall('sheetClosing', <String, Object?>{})),
      (_) => replied = true,
    );
    await Future<void>.delayed(Duration.zero);
    expect(replied, isFalse);

    cleanup.complete();
    await reply;
    expect(replied, isTrue);
  });

  testWidgets('a controller sends a Flutter sheet messages and closes it with a result', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('page'))));
    final controller = NativeSheetController();
    final messages = <Object?>[];
    Object? result;
    unawaited(
      showNativeSheet<Object?>(
        context: tester.element(find.text('page')),
        controller: controller,
        builder: (context) => _MessageLog(stream: NativeSheet.messages(context), into: messages),
      ).then((r) => result = r),
    );
    await tester.pumpAndSettle();
    expect(controller.isOpen, isTrue);

    await controller.send('refreshed');
    await tester.pump();
    expect(messages, ['refreshed']);

    await controller.close('done');
    await tester.pumpAndSettle();
    expect(result, 'done');
    expect(controller.isOpen, isFalse);
    expect(find.byType(_MessageLog), findsNothing);
  });
}

class _MountCounter extends StatefulWidget {
  const _MountCounter({super.key, required this.onMount});

  final VoidCallback onMount;

  @override
  State<_MountCounter> createState() => _MountCounterState();
}

class _MountCounterState extends State<_MountCounter> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _MessageLog extends StatefulWidget {
  const _MessageLog({required this.stream, required this.into});

  final Stream<Object?> stream;
  final List<Object?> into;

  @override
  State<_MessageLog> createState() => _MessageLogState();
}

class _MessageLogState extends State<_MessageLog> {
  late final StreamSubscription<Object?> _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = widget.stream.listen(widget.into.add);
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

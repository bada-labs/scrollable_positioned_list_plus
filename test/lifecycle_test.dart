import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scrollable_positioned_list_plus/scrollable_positioned_list_plus.dart';

import 'test_app.dart';

void main() {
  const scrollDuration = Duration(milliseconds: 300);

  Widget buildList(
    int itemCount, {
    int initialScrollIndex = 0,
    ItemScrollController? itemScrollController,
    ScrollOffsetController? scrollOffsetController,
    ScrollOffsetListener? scrollOffsetListener,
  }) {
    return TestApp(
      home: ScrollablePositionedList.builder(
        itemCount: itemCount,
        initialScrollIndex: initialScrollIndex,
        itemScrollController: itemScrollController,
        scrollOffsetController: scrollOffsetController,
        scrollOffsetListener: scrollOffsetListener,
        itemBuilder: (context, index) {
          RangeError.checkValidIndex(index, null, null, itemCount);
          return SizedBox(height: 100, child: Text('Item $index'));
        },
      ),
    );
  }

  double topOf(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  group('A list that is still empty', () {
    testWidgets('keeps its initial index until items arrive', (tester) async {
      await tester.pumpWidget(buildList(0, initialScrollIndex: 5));
      await tester.pumpWidget(buildList(0, initialScrollIndex: 5));
      await tester.pumpWidget(buildList(50, initialScrollIndex: 5));

      expect(topOf(tester, 'Item 5'), 0);
    });

    testWidgets('can be jumped before items arrive', (tester) async {
      final controller = ItemScrollController();
      await tester.pumpWidget(buildList(0, itemScrollController: controller));
      controller.jumpTo(index: 3);
      await tester.pump();
      await tester.pumpWidget(buildList(50, itemScrollController: controller));

      expect(topOf(tester, 'Item 0'), 0);
    });

    testWidgets('can be scrolled before items arrive', (tester) async {
      final controller = ItemScrollController();
      await tester.pumpWidget(buildList(0, itemScrollController: controller));
      unawaited(controller.scrollTo(index: 3, duration: scrollDuration));
      await tester.pumpAndSettle();
      await tester.pumpWidget(buildList(50, itemScrollController: controller));

      expect(topOf(tester, 'Item 0'), 0);
    });
  });

  testWidgets('offset changes are reported after every long scroll', (
    tester,
  ) async {
    final controller = ItemScrollController();
    final listener = ScrollOffsetListener.create(
      recordProgrammaticScrolls: false,
    );
    var reportedOffset = 0.0;
    listener.changes.listen((change) => reportedOffset += change);
    await tester.pumpWidget(
      buildList(
        500,
        itemScrollController: controller,
        scrollOffsetListener: listener,
      ),
    );

    for (final index in [200, 400, 100]) {
      unawaited(controller.scrollTo(index: index, duration: scrollDuration));
      await tester.pumpAndSettle();
      expect(topOf(tester, 'Item $index'), 0);

      reportedOffset = 0;
      await tester.drag(
        find.byType(ScrollablePositionedList),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(reportedOffset, 200, reason: 'after scrolling to $index');
    }
  });

  testWidgets('a replaced ScrollOffsetController is attached', (tester) async {
    final first = ScrollOffsetController();
    final second = ScrollOffsetController();
    await tester.pumpWidget(buildList(50, scrollOffsetController: first));
    await tester.pumpWidget(buildList(50, scrollOffsetController: second));

    unawaited(second.animateScroll(offset: 100, duration: scrollDuration));
    await tester.pumpAndSettle();

    expect(topOf(tester, 'Item 1'), 0);
  });

  group('The scrollTo future completes', () {
    testWidgets('when the list is removed before it starts', (tester) async {
      final controller = ItemScrollController();
      await tester.pumpWidget(buildList(500, itemScrollController: controller));
      var isComplete = false;
      unawaited(
        controller
            .scrollTo(index: 200, duration: scrollDuration)
            .then((_) => isComplete = true),
      );
      await tester.pumpWidget(const SizedBox());

      expect(isComplete, isTrue);
    });

    testWidgets('when another scroll replaces it before it starts', (
      tester,
    ) async {
      final controller = ItemScrollController();
      await tester.pumpWidget(buildList(500, itemScrollController: controller));
      final completed = <int>[];
      for (final index in [200, 300]) {
        unawaited(
          controller
              .scrollTo(index: index, duration: scrollDuration)
              .then((_) => completed.add(index)),
        );
      }
      await tester.pumpAndSettle();

      expect(completed, [200, 300]);
      expect(topOf(tester, 'Item 300'), 0);
    });

    testWidgets('when the list is removed while a replacement waits', (
      tester,
    ) async {
      final controller = ItemScrollController();
      await tester.pumpWidget(buildList(500, itemScrollController: controller));
      final completed = <int>[];
      for (final index in [200, 300]) {
        unawaited(
          controller
              .scrollTo(index: index, duration: scrollDuration)
              .then((_) => completed.add(index)),
        );
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      expect(completed, [200, 300]);
    });
  });
}

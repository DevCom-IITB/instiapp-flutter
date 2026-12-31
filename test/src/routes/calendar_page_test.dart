import 'package:InstiApp/src/api/model/calendar_item.dart';
import 'package:InstiApp/src/api/response/calendar_feed_response.dart';
import 'package:InstiApp/src/bloc_provider.dart';
import 'package:InstiApp/src/blocs/ia_bloc.dart';
import 'package:InstiApp/src/blocs/new_calendar_bloc.dart';
import 'package:InstiApp/src/components/calendarPage/datesRowWidget.dart';
import 'package:InstiApp/src/components/calendarPage/eventsSectionWidget.dart';
import 'package:InstiApp/src/components/calendarPage/listView.dart';
import 'package:InstiApp/src/components/calendarPage/monthGridCalendarScroll.dart';
import 'package:InstiApp/src/components/calendarPage/monthViewScroll.dart';
import 'package:InstiApp/src/components/calendarPage/monthViewWidget.dart';
import 'package:InstiApp/src/components/calendarPage/weekViewScroll.dart';
import 'package:InstiApp/src/routes/newCalendarPage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _CalendarBloc extends Fake implements InstiAppBloc {
  _CalendarBloc([this.calendarItems = const []]);

  final List<CalendarItem> calendarItems;

  @override
  Future<CalendarFeedResponse> loadCalendarRange(
    DateTime start,
    DateTime end, {
    bool freshSnapshot = false,
  }) async {
    return CalendarFeedResponse(items: calendarItems);
  }
}

void main() {
  setUpAll(() async {
    final font = FontLoader('DM Sans')
      ..addFont(
          rootBundle.load('fonts/DM_Sans/DMSans-VariableFont_opsz,wght.ttf'));
    await font.load();
  });

  testWidgets('dates outside the visible month are dimmed across years',
      (tester) async {
    final cubit = NewCalendarCubit(initialDate: DateTime(2026, 12, 31));
    addTearDown(cubit.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NewCalendarScope(
            cubit: cubit,
            child: DatesRowWidget(
              datesArray:
                  List.generate(7, (index) => DateTime(2026, 12, 27 + index)),
            ),
          ),
        ),
      ),
    );

    double opacityOf(String day) =>
        tester.widget<Text>(find.text(day)).style!.color!.a;

    expect(opacityOf('30'), 1);
    expect(opacityOf('31'), 1);
    expect(opacityOf('1'), 0.45);
    expect(opacityOf('2'), 0.45);

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(cubit.selectedDate, DateTime(2027, 1, 1));
    expect(opacityOf('31'), 0.45);
    expect(opacityOf('1'), 1);
    expect(opacityOf('2'), 1);
  });

  testWidgets('calendar handle opens the compact month before the event grid',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 917);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      BlocProvider(
        _CalendarBloc(),
        child: MaterialApp(
          home: Padding(
            padding: const EdgeInsets.only(bottom: 80),
            child: CalendarPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final handle = find.byType(DragHandleWidget);
    final handleBar = find.descendant(
      of: handle,
      matching: find.byType(DecoratedBox),
    );
    final week = find.byType(WeekCalendarScroll);
    final compactMonth = find.byType(MonthCalendarScroll);
    final month = find.byType(MonthGridCalendarScroll);
    final events = find.byType(EventsSectionWidget);
    final selectedDay = tester.widget<EventsSectionWidget>(events).day;
    double opacityOfView(Finder view) {
      return tester
          .widget<Opacity>(
            find.ancestor(of: view, matching: find.byType(Opacity)).last,
          )
          .opacity;
    }

    expect(week, findsOneWidget);
    final dayHandleSize = tester.getSize(handle);
    final dayHandleBarSize = tester.getSize(handleBar);

    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(compactMonth, findsOneWidget);
    expect(week, findsNothing);
    expect(month, findsNothing);
    expect(events, findsOneWidget);
    expect(tester.getSize(handle), dayHandleSize);
    expect(tester.getSize(handleBar), dayHandleBarSize);

    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(month, findsOneWidget);
    expect(compactMonth, findsNothing);
    expect(events, findsNothing);
    expect(tester.getSize(handle), dayHandleSize);
    expect(tester.getSize(handleBar), dayHandleBarSize);

    await tester.drag(handle, const Offset(0, -24));
    await tester.pumpAndSettle();
    expect(compactMonth, findsOneWidget);
    expect(month, findsNothing);

    await tester.drag(handle, const Offset(0, -24));
    await tester.pumpAndSettle();
    expect(compactMonth, findsNothing);
    expect(week, findsOneWidget);
    expect(tester.widget<EventsSectionWidget>(events).day, selectedDay);

    await tester.drag(handle, const Offset(0, 24));
    await tester.pumpAndSettle();
    expect(compactMonth, findsOneWidget);
    expect(month, findsNothing);

    await tester.drag(compactMonth, const Offset(-300, 0));
    await tester.pumpAndSettle();
    final nextMonth = DateTime(selectedDay.year, selectedDay.month + 1);
    final cubit = tester
        .element(compactMonth)
        .getInheritedWidgetOfExactType<NewCalendarScope>()!
        .notifier!;
    expect(cubit.currentDate, nextMonth);

    await tester.drag(handle, const Offset(0, 24));
    await tester.pumpAndSettle();
    expect(month, findsOneWidget);
    expect(compactMonth, findsNothing);
    expect(cubit.currentDate, nextMonth);
    expect(
      tester.widget<MonthGridCalendarScroll>(month).pageController!.page,
      10001,
    );

    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(week, findsOneWidget);

    final dayPosition = tester.getCenter(handle);
    final expandDrag = await tester.startGesture(dayPosition);
    await expandDrag.moveBy(const Offset(0, 90));
    await tester.pump();
    expect(tester.getCenter(handle).dy, closeTo(dayPosition.dy + 90, 1));
    expect(opacityOfView(week), inExclusiveRange(0, 1));

    await expandDrag.moveBy(const Offset(0, 140));
    await tester.pump();
    expect(compactMonth, findsOneWidget);
    expect(opacityOfView(compactMonth), closeTo(1, 0.01));

    await expandDrag.moveBy(const Offset(0, 150));
    await tester.pump();
    expect(opacityOfView(month), inExclusiveRange(0, 1));
    await expandDrag.up();
    await tester.pumpAndSettle();
    expect(month, findsOneWidget);

    final monthPosition = tester.getCenter(handle);
    final collapseDrag = await tester.startGesture(monthPosition);
    await collapseDrag.moveBy(const Offset(0, -90));
    await tester.pump();
    expect(tester.getCenter(handle).dy, closeTo(monthPosition.dy - 90, 1));
    expect(opacityOfView(month), inExclusiveRange(0, 1));

    await collapseDrag.moveBy(const Offset(0, -190));
    await tester.pump();
    expect(opacityOfView(compactMonth), closeTo(1, 0.01));
    await collapseDrag.cancel();
    await tester.pumpAndSettle();
    expect(tester.getCenter(handle).dy, monthPosition.dy);

    await tester.tapAt(const Offset(370, 26));
    await tester.pumpAndSettle();
    final menuFill = find.ancestor(
      of: find.text('Month'),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Material && widget.color == const Color(0xFFF6F6F6),
      ),
    );
    expect(menuFill, findsWidgets);
  });

  testWidgets('compact month includes the sixth week and dims adjacent dates',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 917);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final cubit = NewCalendarCubit(initialDate: DateTime(2026, 8, 10));
    addTearDown(cubit.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NewCalendarScope(
            cubit: cubit,
            child: SizedBox(
              height: 300,
              child: MonthViewWidget(
                monthOffset: (2026 - now.year) * 12 + 8 - now.month,
              ),
            ),
          ),
        ),
      ),
    );

    final weeks = find.byType(DatesRowWidget);
    expect(weeks, findsNWidgets(6));
    double opacityOf(String day) => tester
        .widget<Text>(find.descendant(of: weeks.last, matching: find.text(day)))
        .style!
        .color!
        .a;

    expect(opacityOf('31'), 1);
    expect(opacityOf('1'), closeTo(0.45, 0.01));
  });

  testWidgets('calendar list shows an up arrow after scrolling',
      (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final selectedDate = DateTime(2026, 12, 15);
    final events = [
      for (final day in [1, selectedDate.day])
        for (var index = 0; index < 16; index++)
          CalendarItem(
            uid: '$day-$index',
            title: 'Event $index',
            startTime: DateTime(2026, 12, day, 9).toIso8601String(),
            endTime: DateTime(2026, 12, day, 10).toIso8601String(),
            all_day: false,
          ),
    ];
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 917);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      BlocProvider(
        _CalendarBloc(events),
        child: MaterialApp(
          home: Scaffold(
            body: ListViewWidget(
              selectedDate: selectedDate,
              controller: controller,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final arrow = find.byIcon(Icons.arrow_upward);
    expect(arrow, findsNothing);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(arrow, findsOneWidget);
    expect(controller.position.minScrollExtent, lessThan(0));

    await tester.tap(arrow);
    await tester.pumpAndSettle();
    expect(controller.position.pixels, controller.position.minScrollExtent);
    expect(arrow, findsNothing);
  });
}

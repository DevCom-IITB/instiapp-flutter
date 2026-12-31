import 'package:InstiApp/src/bloc_provider.dart';
import 'package:InstiApp/src/components/calendarPage/eventsSectionWidget.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:InstiApp/src/utils/responsive.dart';
import 'package:flutter_svg/svg.dart';
import 'package:InstiApp/src/api/response/calendar_feed_response.dart';
import '../components/calendarPage/monthSelectMenuWidget.dart';
import '../components/calendarPage/calendarHeaderRow.dart';
import '../components/calendarPage/calendarFilters.dart';
import '../components/calendarPage/listView.dart';
import '../components/calendarPage/weekViewScroll.dart';
import '../components/calendarPage/monthGridCalendarScroll.dart';
import '../blocs/new_calendar_bloc.dart';

class CalendarPage extends StatefulWidget {
  @override
  _CalendarPageState createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage>
    with SingleTickerProviderStateMixin {
  String bodyID = "";
  bool searchMode = false;
  CalendarFeedResponse? _calendarResponse;
  late final NewCalendarCubit _calendarCubit;
  String _selectedView = 'day';
  bool _showMonthSelector = false;
  int _filterVersion = 0;
  double _handleDragDistance = 0;
  late final AnimationController _calendarExpansion;

  double get _dayHeight => Responsive.width(70, context);
  double get _monthHeight =>
      Responsive.height(_showMonthSelector ? 450 : 580, context);

  static const _dayFade = Interval(0, 0.5, curve: Curves.easeInOut);
  static const _monthFade = Interval(0.5, 1, curve: Curves.easeInOut);
// inside _ExplorePageState
  final ScrollController _listController = ScrollController();
  double _maxScrollOffset = double.infinity;
  final double _clampFraction = 0.4; // change to desired fraction (0.0 - 1.0)

  final PageController _weekPageController = PageController(initialPage: 10000);
  final PageController _monthPageController =
      PageController(initialPage: 10000);

  void _onTodayTap() {
    _calendarCubit.resetToToday();
    if (_listController.hasClients) {
      // The list anchors the selected date at offset zero.
      _listController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
    if (_weekPageController.hasClients) {
      _weekPageController.animateToPage(
        10000,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
    if (_monthPageController.hasClients) {
      _monthPageController.animateToPage(
        10000,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  DateTime _findSunday(DateTime date) {
    return date.subtract(Duration(days: date.weekday % 7));
  }

  int _getWeekOffset(DateTime targetDate) {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime currentWeekSunday = _findSunday(today);
    final DateTime targetWeekSunday = _findSunday(targetDate);
    final int differenceInDays =
        targetWeekSunday.difference(currentWeekSunday).inDays;
    return (differenceInDays / 7).round();
  }

  Future<void> _fetchCalendarFeed() async {
    final bloc = BlocProvider.of(context)!.bloc;

    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 1);

    try {
      final response = await bloc.loadCalendarRange(start, end);
      if (!mounted) {
        return;
      }
      setState(() {
        _calendarResponse = response;
      });
    } catch (e) {
      debugPrint('Dio error type: ${e.toString()}');
      if (mounted) {
        setState(() {
          _calendarResponse = CalendarFeedResponse(items: []);
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _calendarCubit = NewCalendarCubit();
    _calendarExpansion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchCalendarFeed();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_listController.hasClients) {
        final maxExtent = _listController.position.maxScrollExtent;
        _maxScrollOffset = maxExtent * _clampFraction;
      }
    });

    // prevent going past the allowed offset
    _listController.addListener(() {
      if (_listController.hasClients &&
          _listController.offset > _maxScrollOffset) {
        _listController.jumpTo(_maxScrollOffset);
      }
    });
  }

  @override
  void dispose() {
    _calendarExpansion.dispose();
    _calendarCubit.dispose();
    _listController.dispose();
    _weekPageController.dispose();
    _monthPageController.dispose();

    super.dispose();
  }

  void _showCalendarView(String view, DateTime date) {
    if (view == _selectedView) return;

    setState(() => _selectedView = view);
    _calendarCubit.setVisibleDate(date);

    if (view == 'list') return;

    _settleCalendar();
    _positionCalendarView(view, date);
  }

  void _positionCalendarView(String view, DateTime date) {
    final controller =
        view == 'month' ? _monthPageController : _weekPageController;
    final now = DateTime.now();
    final offset = view == 'month'
        ? (date.year - now.year) * 12 + date.month - now.month
        : _getWeekOffset(date);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && controller.hasClients) {
        controller.jumpToPage(10000 + offset);
      }
    });
  }

  void _toggleCalendarView() {
    if (_selectedView == 'day') {
      _showCalendarView('month', _calendarCubit.currentDate);
    } else {
      _showCalendarView('day', _calendarCubit.selectedDate);
    }
  }

  void _settleCalendar() {
    _calendarExpansion.animateTo(
      _selectedView == 'month' ? 1 : 0,
      curve: Curves.easeInOutCubic,
    );
  }

  void _handleDragStart(DragStartDetails details) {
    _calendarExpansion.stop();
    _handleDragDistance = 0;
    if (_selectedView == 'day') {
      _positionCalendarView('month', _calendarCubit.currentDate);
    } else {
      _positionCalendarView('day', _calendarCubit.selectedDate);
    }
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final delta = details.delta.dy;
    _handleDragDistance += delta;
    _calendarExpansion.value += delta / (_monthHeight - _dayHeight);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_handleDragDistance > 0 ||
        (_selectedView == 'month' && _handleDragDistance < 0)) {
      _toggleCalendarView();
    } else {
      _settleCalendar();
    }
  }

  Widget _buildCalendarView() {
    final isMonth = _selectedView == 'month';
    return AnimatedBuilder(
      animation: _calendarExpansion,
      builder: (context, _) {
        final progress = _calendarExpansion.value;
        final dayOpacity = 1 - _dayFade.transform(progress);
        final monthOpacity = _monthFade.transform(progress);
        return SizedBox(
          height: _dayHeight + (_monthHeight - _dayHeight) * progress,
          child: Stack(
            children: [
              if (progress < 1 || !isMonth)
                Positioned(
                  key: const ValueKey('calendar-day'),
                  top: 0,
                  left: 0,
                  right: 0,
                  height: _dayHeight,
                  child: IgnorePointer(
                    ignoring: isMonth || dayOpacity == 0,
                    child: Opacity(
                      opacity: dayOpacity,
                      child: WeekCalendarScroll(
                        key: const PageStorageKey('calendar-week-pages'),
                        pageController: _weekPageController,
                        onDateSelected: _calendarCubit.selectDate,
                        onVisibleDateChanged: (date) {
                          if (_selectedView == 'day') {
                            _calendarCubit.setVisibleDate(date);
                          }
                        },
                      ),
                    ),
                  ),
                ),
              if (progress > 0 || isMonth)
                Positioned(
                  key: const ValueKey('calendar-month'),
                  top: 0,
                  left: 0,
                  right: 0,
                  height: _monthHeight,
                  child: IgnorePointer(
                    ignoring: !isMonth || monthOpacity == 0,
                    child: Opacity(
                      opacity: monthOpacity,
                      child: MonthGridCalendarScroll(
                        key: const PageStorageKey('calendar-month-pages'),
                        filterVersion: _filterVersion,
                        pageController: _monthPageController,
                        onDateSelected: (date) {
                          _calendarCubit.selectDate(date);
                          _showCalendarView('day', date);
                        },
                        onVisibleDateChanged: (date) {
                          if (_selectedView == 'month') {
                            _calendarCubit.setVisibleDate(date);
                          }
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
    ));
    return NewCalendarScope(
      cubit: _calendarCubit,
      child: AnimatedBuilder(
        animation: _calendarCubit,
        builder: (context, _) {
          final calendarCubit = NewCalendarScope.of(context);
          final visibleDate = calendarCubit.currentDate;

          return Scaffold(
              // backgroundColor: Color.from(alpha: 1, red: 0.965, green: 0.965, blue: 0.965),
              backgroundColor: Color(0xFFF6F6F6),
              extendBodyBehindAppBar: true,
              body: Stack(children: [
                Container(
                    child: Column(
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: Responsive.width(16, context)),
                      child: SafeArea(
                          bottom: false,
                          child: Column(children: [
                            // SizedBox(height: Responsive.height(10.5, context)),
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                Center(
                                  child: Text('My Calendar',
                                      style: TextStyle(
                                        fontSize: Responsive.text(24, context),
                                        fontWeight: FontWeight.w700,
                                        fontFamily: 'DM Sans',
                                        color: Color.fromRGBO(15, 22, 32, 1),
                                      )),
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Container(
                                      width: Responsive.width(52, context),
                                      height: Responsive.height(52, context),
                                      decoration: ShapeDecoration(
                                        color: const Color(0xCCEBEBEB),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(25),
                                        ),
                                      ),
                                      // child: SizedBox(
                                      //   width: Responsive.width(16, context),
                                      //   height: Responsive.height(16, context),
                                      //   child: SvgPicture.asset(
                                      //     'assets/calendar/list.svg',
                                      //     fit: BoxFit.scaleDown,
                                      //   ),
                                      // ),
                                      child: GestureDetector(
                                        onTap: () async {
                                          print('Icon tapped!');

                                          var value = await showMenu<String>(
                                            context: context,
                                            color: const Color(0xFFF6F6F6),
                                            surfaceTintColor:
                                                Colors.transparent,
                                            position: RelativeRect.fromLTRB(
                                              MediaQuery.of(context).size.width,
                                              kToolbarHeight,
                                              0,
                                              0,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(24),
                                            ),
                                            items: <PopupMenuEntry<String>>[
                                              PopupMenuItem(
                                                value: 'day',
                                                height: 45,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                ),
                                                child: Row(
                                                  children: const [
                                                    Icon(Icons.view_day,
                                                        size: 28),
                                                    SizedBox(width: 12),
                                                    Text(
                                                      "Day",
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: 'month',
                                                height: 45,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                ),
                                                child: Row(
                                                  children: const [
                                                    Icon(
                                                        Icons
                                                            .calendar_view_month,
                                                        size: 28),
                                                    SizedBox(width: 12),
                                                    Text(
                                                      "Month",
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const PopupMenuDivider(
                                                height: 2,
                                              ),
                                              PopupMenuItem(
                                                value: 'list',
                                                height: 45,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                ),
                                                child: Row(
                                                  children: const [
                                                    Icon(Icons.list, size: 28),
                                                    SizedBox(width: 12),
                                                    Text(
                                                      "List",
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          );
                                          if (mounted && value != null) {
                                            final date = value == 'day'
                                                ? calendarCubit.selectedDate
                                                : calendarCubit.currentDate;
                                            _showCalendarView(value, date);
                                          }
                                          print(
                                              'Selected: $_selectedView and value: $value');
                                        },
                                        child: SizedBox(
                                          width: Responsive.width(16, context),
                                          height:
                                              Responsive.height(16, context),
                                          child: SvgPicture.asset(
                                            'assets/calendar/list.svg',
                                            fit: BoxFit.scaleDown,
                                          ),
                                        ),
                                      )),
                                )
                              ],
                            ),
                          ])),
                    ),
                    SizedBox(height: Responsive.width(20, context)),
                    Container(
                      width: double.infinity,
                      padding: _selectedView == 'month'
                          ? EdgeInsets.only(
                              bottom: Responsive.height(12, context))
                          : EdgeInsets.zero,
                      decoration: BoxDecoration(
                        border: (_selectedView != 'list')
                            ? Border(
                                bottom: BorderSide(
                                  color: const Color(0xFFD2D5DA),
                                  width: Responsive.height(1, context),
                                ),
                              )
                            : null,
                      ),
                      child: _selectedView == 'list'
                          ? Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: Responsive.width(16, context)),
                              child: Column(
                                children: [
                                  CalendarHeaderRow(
                                    currentDate: visibleDate,
                                    onMonthTap: () {
                                      print('Month header tapped');
                                      setState(() {
                                        _showMonthSelector =
                                            !_showMonthSelector;
                                      });
                                    },
                                    onFilterTap: () async {
                                      await showCalendarFiltersBottomSheet(
                                          context);
                                      if (mounted) {
                                        setState(() {
                                          _filterVersion++;
                                        });
                                      }
                                    },
                                    onTodayTap: _onTodayTap,
                                  ),
                                  AnimatedSize(
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeInOut,
                                    child: _showMonthSelector
                                        ? Padding(
                                            padding: EdgeInsets.only(
                                                top: Responsive.height(12, context)),
                                            child: MonthSelectMenuWidget(
                                                selectedMonth: visibleDate.month,
                                                onMonthSelected: (monthIndex) {
                                              final now = DateTime.now();
                                              final currentSelected =
                                                  calendarCubit.selectedDate;
                                              // int day = currentSelected.day;
                                              int day = 1;
                                              final lastDayOfTargetMonth =
                                                  DateTime(currentSelected.year,
                                                          monthIndex + 1, 0)
                                                      .day;
                                              if (day > lastDayOfTargetMonth) {
                                                day = lastDayOfTargetMonth;
                                              }
                                              final targetDate = DateTime(
                                                  currentSelected.year,
                                                  monthIndex,
                                                  day);
                                              calendarCubit
                                                  .selectDate(targetDate);

                                              final int monthOffset =
                                                  (currentSelected.year -
                                                              now.year) *
                                                          12 +
                                                      (monthIndex - now.month);
                                              if (_monthPageController
                                                  .hasClients) {
                                                _monthPageController
                                                    .animateToPage(
                                                  10000 + monthOffset,
                                                  duration: const Duration(
                                                      milliseconds: 300),
                                                  curve: Curves.easeInOut,
                                                );
                                              }

                                              final int weekOffset =
                                                  _getWeekOffset(targetDate);
                                              if (_weekPageController
                                                  .hasClients) {
                                                _weekPageController
                                                    .animateToPage(
                                                  10000 + weekOffset,
                                                  duration: const Duration(
                                                      milliseconds: 300),
                                                  curve: Curves.easeInOut,
                                                );
                                              }
                                              Future.delayed(
                                                  const Duration(
                                                      milliseconds: 0), () {
                                                if (mounted) {
                                                  calendarCubit.setVisibleDate(
                                                      targetDate);
                                                }
                                              });
                                            },
                                          ))
                                        : const SizedBox(),
                                  )
                                ],
                              ),
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              spacing: Responsive.height(16, context),
                              children: [
                                Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.symmetric(
                                      horizontal:
                                          Responsive.width(16, context)),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.start,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    spacing: Responsive.height(16, context),
                                    children: [
                                      CalendarHeaderRow(
                                        currentDate: visibleDate,
                                        onMonthTap: () {
                                          print('Month header tapped');
                                          setState(() {
                                            _showMonthSelector =
                                                !_showMonthSelector;
                                          });
                                        },
                                        onFilterTap: () async {
                                          await showCalendarFiltersBottomSheet(
                                              context);
                                          if (mounted) {
                                            setState(() {
                                              _filterVersion++;
                                            });
                                          }
                                        },
                                        onTodayTap: _onTodayTap,
                                      ),
                                      AnimatedSize(
                                        duration:
                                            const Duration(milliseconds: 300),
                                        curve: Curves.easeInOut,
                                        child: _showMonthSelector
                                            ? Padding(
                                                padding: EdgeInsets.only(
                                                    top: Responsive.height(12, context)),
                                                child: MonthSelectMenuWidget(
                                                  selectedMonth:
                                                      visibleDate.month,
                                                  onMonthSelected: (monthIndex) {
                                                    final now = DateTime.now();
                                                    final currentSelected =
                                                        calendarCubit
                                                            .selectedDate;
                                                    // int day = currentSelected.day;
                                                    int day = 1;
                                                    final lastDayOfTargetMonth =
                                                        DateTime(
                                                                currentSelected
                                                                    .year,
                                                                monthIndex + 1,
                                                                0)
                                                            .day;
                                                    if (day >
                                                        lastDayOfTargetMonth) {
                                                      day = lastDayOfTargetMonth;
                                                    }
                                                    final targetDate = DateTime(
                                                        currentSelected.year,
                                                        monthIndex,
                                                        day);
                                                    calendarCubit
                                                        .selectDate(targetDate);

                                                    final int monthOffset =
                                                        (currentSelected.year -
                                                                    now.year) *
                                                                12 +
                                                            (monthIndex -
                                                                now.month);
                                                    if (_monthPageController
                                                        .hasClients) {
                                                      _monthPageController
                                                          .jumpToPage(
                                                        10000 + monthOffset,
                                                      );
                                                    }

                                                    final int weekOffset =
                                                        _getWeekOffset(
                                                            targetDate);
                                                    if (_weekPageController
                                                        .hasClients) {
                                                      _weekPageController
                                                          .jumpToPage(
                                                        10000 + weekOffset,
                                                      );
                                                    }
                                                    Future.delayed(
                                                        const Duration(
                                                            milliseconds: 50),
                                                        () {
                                                      if (mounted) {
                                                        calendarCubit
                                                            .setVisibleDate(
                                                                targetDate);
                                                      }
                                                    });
                                                  },
                                                ),
                                              )
                                            : const SizedBox(),
                                      ),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        spacing: 0,
                                        children: [
                                          _buildCalendarView(),
                                          if (_selectedView != 'month' ||
                                              !_showMonthSelector)
                                            GestureDetector(
                                              onTap: _toggleCalendarView,
                                              dragStartBehavior:
                                                  DragStartBehavior.down,
                                              onVerticalDragStart:
                                                  _handleDragStart,
                                              onVerticalDragUpdate:
                                                  _handleDragUpdate,
                                              onVerticalDragCancel:
                                                  _settleCalendar,
                                              onVerticalDragEnd:
                                                  _handleDragEnd,
                                              child: Listener(
                                                onPointerCancel: (_) {
                                                  _handleDragDistance = 0;
                                                },
                                                child: AnimatedBuilder(
                                                  animation: _calendarExpansion,
                                                  builder: (context, _) =>
                                                      DragHandleWidget(
                                                    expansion:
                                                        _calendarExpansion.value,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                    if (_selectedView == 'list')
                      Expanded(
                        child: ListViewWidget(
                          key: ValueKey(
                              '${calendarCubit.selectedDate}_$_filterVersion'),
                          controller: _listController,
                          selectedDate: calendarCubit.selectedDate,
                        ),
                      )
                    else
                      Expanded(
                        child: AnimatedBuilder(
                          animation: _calendarExpansion,
                          builder: (context, child) {
                            final opacity =
                                1 - _dayFade.transform(_calendarExpansion.value);
                            if (opacity == 0) return const SizedBox.shrink();

                            return IgnorePointer(
                              ignoring: _selectedView != 'day',
                              child: Opacity(opacity: opacity, child: child),
                            );
                          },
                          child: SingleChildScrollView(
                            padding: EdgeInsets.only(
                                bottom: Responsive.height(100, context)),
                            child: EventsSectionWidget(
                              key: ValueKey(
                                  '${calendarCubit.selectedDate}_$_filterVersion'),
                              day: calendarCubit.selectedDate,
                              topMargin: 16,
                            ),
                          ),
                        ),
                      ),
                  ],
                )),
              ]));
        },
      ),
    );
  }
}

class DragHandleWidget extends StatelessWidget {
  final double expansion;

  const DragHandleWidget({required this.expansion});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.transparent, // Makes the entire width interactive
      padding: EdgeInsets.symmetric(
        vertical: Responsive.height(11 + 3 * expansion, context),
      ),
      child: Center(
        child: Container(
          width: Responsive.width(60, context),
          height: Responsive.height(5 + 3 * expansion, context),
          decoration: ShapeDecoration(
            color: const Color(0xFFD2D5DA),
            shape: RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.circular(Responsive.width(100, context)),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:math' as math;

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
import '../components/calendarPage/monthViewScroll.dart';
import '../blocs/new_calendar_bloc.dart';

enum _CalendarView { day, compactMonth, month, list }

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
  _CalendarView _selectedView = _CalendarView.day;
  bool _showMonthSelector = false;
  int _filterVersion = 0;
  double _handleDragDistance = 0;
  late final AnimationController _calendarExpansion;

  double get _dayHeight => Responsive.width(70, context);
  double get _monthHeight =>
      Responsive.height(_showMonthSelector ? 450 : 580, context);
  double get _compactMonthHeight => math.min(
        Responsive.width(300, context),
        (_dayHeight + _monthHeight) / 2,
      );

  static const _compactMonthStop = 0.5;
  static const _dayFade = Interval(0, 0.28, curve: Curves.easeInOut);
  static const _compactMonthFadeIn =
      Interval(0.22, _compactMonthStop, curve: Curves.easeInOut);
  static const _compactMonthFadeOut =
      Interval(_compactMonthStop, 0.78, curve: Curves.easeInOut);
  static const _monthFade = Interval(0.72, 1, curve: Curves.easeInOut);
// inside _ExplorePageState
  final ScrollController _listController = ScrollController();
  double _maxScrollOffset = double.infinity;
  final double _clampFraction = 0.4; // change to desired fraction (0.0 - 1.0)

  final PageController _weekPageController = PageController(initialPage: 10000);
  final PageController _compactMonthPageController =
      PageController(initialPage: 10000);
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
    for (final controller in [
      _weekPageController,
      _compactMonthPageController,
      _monthPageController,
    ]) {
      if (controller.hasClients) {
        controller.animateToPage(
          10000,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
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
    _compactMonthPageController.dispose();
    _monthPageController.dispose();

    super.dispose();
  }

  void _showCalendarView(_CalendarView view) {
    if (view == _selectedView) {
      _settleCalendar();
      return;
    }

    final visibleDate = _calendarCubit.currentDate;
    final date =
        view == _CalendarView.day ? _calendarCubit.selectedDate : visibleDate;
    final previousView = _selectedView;
    setState(() => _selectedView = view);
    _calendarCubit.setVisibleDate(date);

    if (view == _CalendarView.list) return;

    _settleCalendar();
    _positionCalendarView(view, date);
    if (view != _CalendarView.compactMonth &&
        previousView != _CalendarView.compactMonth) {
      _positionCalendarView(_CalendarView.compactMonth, visibleDate);
    }
  }

  void _positionCalendarView(_CalendarView view, DateTime date) {
    final PageController controller;
    switch (view) {
      case _CalendarView.day:
        controller = _weekPageController;
        break;
      case _CalendarView.compactMonth:
        controller = _compactMonthPageController;
        break;
      case _CalendarView.month:
        controller = _monthPageController;
        break;
      case _CalendarView.list:
        return;
    }
    final now = DateTime.now();
    final offset = view == _CalendarView.day
        ? _getWeekOffset(date)
        : (date.year - now.year) * 12 + date.month - now.month;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && controller.hasClients) {
        controller.jumpToPage(10000 + offset);
        if (_selectedView == view) {
          _calendarCubit.setVisibleDate(date);
        }
      }
    });
  }

  void _toggleCalendarView() {
    if (_selectedView == _CalendarView.day) {
      _showCalendarView(_CalendarView.compactMonth);
    } else if (_selectedView == _CalendarView.compactMonth) {
      _showCalendarView(_CalendarView.month);
    } else {
      _showCalendarView(_CalendarView.day);
    }
  }

  void _settleCalendar() {
    double target = 0;
    if (_selectedView == _CalendarView.compactMonth) {
      target = _compactMonthStop;
    } else if (_selectedView == _CalendarView.month) {
      target = 1;
    }
    _calendarExpansion.animateTo(target, curve: Curves.easeInOutCubic);
  }

  void _onMonthSelected(int month) {
    final date = DateTime(_calendarCubit.currentDate.year, month);
    _calendarCubit.selectDate(date);
    _positionCalendarView(_selectedView, date);
  }

  double _calendarHeight(double progress) {
    if (progress <= _compactMonthStop) {
      return _dayHeight +
          (_compactMonthHeight - _dayHeight) * progress / _compactMonthStop;
    }
    return _compactMonthHeight +
        (_monthHeight - _compactMonthHeight) *
            (progress - _compactMonthStop) /
            (1 - _compactMonthStop);
  }

  void _handleDragStart() {
    _calendarExpansion.stop();
    _handleDragDistance = 0;
    if (_selectedView != _CalendarView.day) {
      _positionCalendarView(_CalendarView.day, _calendarCubit.selectedDate);
    }
    if (_selectedView != _CalendarView.compactMonth) {
      _positionCalendarView(
        _CalendarView.compactMonth,
        _calendarCubit.currentDate,
      );
    }
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final delta = details.delta.dy;
    _handleDragDistance += delta;
    final progress = _calendarExpansion.value;
    final height = _calendarHeight(progress) + delta;
    final nextProgress = height <= _compactMonthHeight
        ? _compactMonthStop *
            (height - _dayHeight) /
            (_compactMonthHeight - _dayHeight)
        : _compactMonthStop +
            (1 - _compactMonthStop) *
                (height - _compactMonthHeight) /
                (_monthHeight - _compactMonthHeight);
    _calendarExpansion.value = nextProgress;
    if (_selectedView != _CalendarView.month &&
        progress <= _compactMonthStop &&
        nextProgress > _compactMonthStop) {
      _positionCalendarView(_CalendarView.month, _calendarCubit.currentDate);
    }
  }

  void _handleDragEnd() {
    final progress = _calendarExpansion.value;
    var target = _selectedView;
    if (_handleDragDistance > 0) {
      if (_selectedView == _CalendarView.day) {
        target =
            progress > 0.75 ? _CalendarView.month : _CalendarView.compactMonth;
      } else if (_selectedView == _CalendarView.compactMonth) {
        target = _CalendarView.month;
      }
    } else if (_handleDragDistance < 0) {
      if (_selectedView == _CalendarView.month) {
        target =
            progress < 0.25 ? _CalendarView.day : _CalendarView.compactMonth;
      } else if (_selectedView == _CalendarView.compactMonth) {
        target = _CalendarView.day;
      }
    }
    _showCalendarView(target);
  }

  Widget _calendarLayer({
    required _CalendarView view,
    required double height,
    required double opacity,
    required Widget child,
  }) {
    return Positioned(
      key: ValueKey(view),
      top: 0,
      left: 0,
      right: 0,
      height: height,
      child: Offstage(
        offstage: opacity == 0,
        child: IgnorePointer(
          ignoring: _selectedView != view,
          child: Opacity(opacity: opacity, child: child),
        ),
      ),
    );
  }

  Widget _buildCalendarView() {
    return AnimatedBuilder(
      animation: _calendarExpansion,
      builder: (context, _) {
        final progress = _calendarExpansion.value;
        return SizedBox(
          height: _calendarHeight(progress),
          child: Stack(
            children: [
              _calendarLayer(
                view: _CalendarView.day,
                height: _dayHeight,
                opacity: 1 - _dayFade.transform(progress),
                child: WeekCalendarScroll(
                  key: const PageStorageKey('calendar-week-pages'),
                  pageController: _weekPageController,
                  onDateSelected: _calendarCubit.selectDate,
                  onVisibleDateChanged: (date) {
                    if (_selectedView == _CalendarView.day) {
                      _calendarCubit.setVisibleDate(date);
                    }
                  },
                ),
              ),
              _calendarLayer(
                view: _CalendarView.compactMonth,
                height: _compactMonthHeight,
                opacity: _compactMonthFadeIn.transform(progress) *
                    (1 - _compactMonthFadeOut.transform(progress)),
                child: MonthCalendarScroll(
                  key: const PageStorageKey('calendar-compact-month-pages'),
                  pageController: _compactMonthPageController,
                  onDateSelected: (date) =>
                      _positionCalendarView(_CalendarView.compactMonth, date),
                  onVisibleDateChanged: (date) {
                    if (_selectedView == _CalendarView.compactMonth) {
                      _calendarCubit.setVisibleDate(date);
                    }
                  },
                ),
              ),
              if (progress > _compactMonthStop ||
                  _selectedView == _CalendarView.month)
                _calendarLayer(
                  view: _CalendarView.month,
                  height: _monthHeight,
                  opacity: _monthFade.transform(progress),
                  child: MonthGridCalendarScroll(
                    key: const PageStorageKey('calendar-month-pages'),
                    pageController: _monthPageController,
                    filterVersion: _filterVersion,
                    onDateSelected: (date) {
                      _calendarCubit.selectDate(date);
                      _showCalendarView(_CalendarView.day);
                    },
                    onVisibleDateChanged: (date) {
                      if (_selectedView == _CalendarView.month) {
                        _calendarCubit.setVisibleDate(date);
                      }
                    },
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

                                          var value =
                                              await showMenu<_CalendarView>(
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
                                            items: <PopupMenuEntry<
                                                _CalendarView>>[
                                              PopupMenuItem(
                                                value: _CalendarView.day,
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
                                                value: _CalendarView.month,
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
                                                value: _CalendarView.list,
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
                                            _showCalendarView(value);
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
                      padding: _selectedView == _CalendarView.month
                          ? EdgeInsets.only(
                              bottom: Responsive.height(12, context))
                          : EdgeInsets.zero,
                      decoration: BoxDecoration(
                        border: (_selectedView != _CalendarView.list)
                            ? Border(
                                bottom: BorderSide(
                                  color: const Color(0xFFD2D5DA),
                                  width: Responsive.height(1, context),
                                ),
                              )
                            : null,
                      ),
                      child: _selectedView == _CalendarView.list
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
                                                    top: Responsive.height(
                                                        12, context)),
                                                child: MonthSelectMenuWidget(
                                                  selectedMonth:
                                                      visibleDate.month,
                                                  onMonthSelected:
                                                      _onMonthSelected,
                                                ),
                                              )
                                            : const SizedBox(),
                                      ),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        spacing: 0,
                                        children: [
                                          _buildCalendarView(),
                                          if (_selectedView !=
                                                  _CalendarView.month ||
                                              !_showMonthSelector)
                                            GestureDetector(
                                              onTap: _toggleCalendarView,
                                              dragStartBehavior:
                                                  DragStartBehavior.down,
                                              onVerticalDragStart: (_) =>
                                                  _handleDragStart(),
                                              onVerticalDragUpdate:
                                                  _handleDragUpdate,
                                              onVerticalDragCancel:
                                                  _settleCalendar,
                                              onVerticalDragEnd: (_) =>
                                                  _handleDragEnd(),
                                              child: Listener(
                                                onPointerCancel: (_) {
                                                  _handleDragDistance = 0;
                                                },
                                                child: const DragHandleWidget(),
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
                    if (_selectedView == _CalendarView.list)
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
                            final opacity = 1 -
                                _compactMonthFadeOut
                                    .transform(_calendarExpansion.value);
                            if (opacity == 0) return const SizedBox.shrink();

                            return IgnorePointer(
                              ignoring: _selectedView == _CalendarView.month,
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
  const DragHandleWidget();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.transparent, // Makes the entire width interactive
      padding: EdgeInsets.symmetric(
        vertical: Responsive.height(11, context),
      ),
      child: Center(
        child: Container(
          width: Responsive.width(60, context),
          height: Responsive.height(5, context),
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

// contains date, and events on that day

import 'package:InstiApp/src/bloc_provider.dart';
import 'package:date_format/date_format.dart';
import 'package:flutter/material.dart';
import 'package:InstiApp/src/utils/responsive.dart';
import '../../api/response/calendar_feed_response.dart';
import '../../api/model/calendar_item.dart';
import 'package:intl/intl.dart';

Future<CalendarFeedResponse?> fetchCalendarEvents(
  BuildContext context,
  DateTime start,
  DateTime end,
) async {
  final bloc = context.findAncestorWidgetOfExactType<BlocProvider>()?.bloc;
  if (bloc == null) return null;

  var sessionHeader = bloc.getSessionIdHeader();
  if (sessionHeader.isEmpty) {
    try {
      await bloc.session
          .firstWhere((session) => session?.sessionid?.isNotEmpty == true)
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
    sessionHeader = bloc.getSessionIdHeader();
  }

  if (sessionHeader.isEmpty) {
    return CalendarFeedResponse(items: []);
  }

  final isoFormat = [yyyy, '-', mm, '-', dd];

  try {
    final response = await bloc.getCalendarFeedCombined(
      sessionHeader,
      formatDate(start, isoFormat),
      formatDate(end, isoFormat),
      'Asia/Kolkata',
    );
    return response;
  } catch (e) {
    debugPrint('Error fetching events for date: $e');
    return CalendarFeedResponse(items: []);
  }
}

class EventsSectionWidget extends StatefulWidget {
  final DateTime day;
  final double topMargin;

  const EventsSectionWidget({
    Key? key,
    required this.day,
    this.topMargin = 20,
  }) : super(key: key);

  @override
  State<EventsSectionWidget> createState() => _EventsSectionWidgetState();
}

class _EventsSectionWidgetState extends State<EventsSectionWidget> {
  late Future<CalendarFeedResponse?> _eventsFuture;

  @override
  void initState() {
    super.initState();
    _eventsFuture = _fetchEvents();
  }

  @override
  void didUpdateWidget(covariant EventsSectionWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.day != widget.day) {
      _eventsFuture = _fetchEvents();
    }
  }

  Future<CalendarFeedResponse?> _fetchEvents() {
    final day = widget.day;
    return fetchCalendarEvents(
      context,
      day,
      DateTime(day.year, day.month, day.day + 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CalendarFeedResponse?>(
      future: _eventsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return const Center(child: Text('Error loading events'));
        }

        final dayItems = snapshot.data!.items
            .where((item) => item.isOnDay(widget.day))
            .toList()
          ..sort(CalendarItem.compareStartTime);
        return DayEventsSection(
          day: widget.day,
          dayItems: dayItems,
          topMargin: widget.topMargin,
        );
      },
    );
  }
}

class DayEventsSection extends StatelessWidget {
  final DateTime day;
  final List<CalendarItem> dayItems;
  final double topMargin;

  const DayEventsSection({
    super.key,
    required this.day,
    required this.dayItems,
    this.topMargin = 20,
  });

  @override
  Widget build(BuildContext context) {
    final allDayItems = dayItems.where((item) => item.all_day);
    final timedItems = dayItems.where((item) => !item.all_day);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Responsive.height(12, context),
      children: [
        Container(
          width: Responsive.width(380, context),
          margin: EdgeInsets.only(top: Responsive.height(topMargin, context)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Responsive.height(4, context),
            children: [
              Row(
                mainAxisSize: MainAxisSize.max,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    '${[
                      'Mon',
                      'Tue',
                      'Wed',
                      'Thu',
                      'Fri',
                      'Sat',
                      'Sun'
                    ][day.weekday - 1]}, ${day.day}${day.day.toString().endsWith('1') ? 'st' : day.day.toString().endsWith('2') ? 'nd' : day.day.toString().endsWith('3') ? 'rd' : 'th'} ${DateFormat('MMM').format(day)}',
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: Responsive.width(16, context),
                      fontFamily: 'DM Sans',
                      fontWeight: FontWeight.w700,
                      height: 1.50,
                      letterSpacing: 0.38,
                    ),
                  ),
                  Text(
                    '${dayItems.length} events',
                    style: TextStyle(
                      color: const Color(0xFF7E8287) /* instiappgrey */,
                      fontSize: Responsive.width(16, context),
                      fontFamily: 'DM Sans',
                      fontWeight: FontWeight.w400,
                      height: 1.50,
                      letterSpacing: 0.38,
                    ),
                  ),
                ],
              ),
              if (allDayItems.isNotEmpty)
                SizedBox(
                  width: Responsive.width(380, context),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Responsive.width(4, context),
                      children: [
                        ...allDayItems.map((item) {
                          final style = item.pillStyle;
                          return Container(
                            height: 28,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 4),
                            decoration: ShapeDecoration(
                              color: style.backgroundColor,
                              shape: RoundedRectangleBorder(
                                side: style.borderColor != null
                                    ? BorderSide(
                                        color: style.borderColor!, width: 1.5)
                                    : BorderSide.none,
                                borderRadius: BorderRadius.circular(50),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              spacing: 4,
                              children: [
                                if (style.dotColor != null)
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: ShapeDecoration(
                                      color: style.dotColor,
                                      shape: OvalBorder(),
                                    ),
                                  ),
                                Text(
                                  item.title,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: style.textColor,
                                    fontSize: 12,
                                    fontFamily: 'DM Sans',
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          );
                        })
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (timedItems.isNotEmpty)
          Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Responsive.height(8, context),
            children: [
              // all events
              ...timedItems.map((item) {
                DateTime eventStart = DateTime.parse(item.startTime).toLocal();
                String eventStartTimeString =
                    DateFormat('hh:mma').format(eventStart);
                DateTime eventEnd = DateTime.parse(item.endTime).toLocal();
                String eventEndTimeString =
                    DateFormat('hh:mma').format(eventEnd);
                final style = item.pillStyle;
                final indicatorColor = style.borderColor ??
                    style.dotColor ??
                    (style.backgroundColor == const Color(0xFFEFEFEF)
                        ? const Color(0xFF7E8287)
                        : style.backgroundColor);

                return Container(
                  width: Responsive.width(380, context),
                  padding: EdgeInsets.only(
                    top: Responsive.height(12, context),
                    left: Responsive.width(18, context),
                    right: Responsive.width(16, context),
                    bottom: Responsive.height(12, context),
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      left: BorderSide(
                        color: indicatorColor,
                        width: 6,
                      ),
                    ),
                    borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(15),
                        bottomLeft: Radius.circular(15),
                        topRight: Radius.circular(15),
                        bottomRight: Radius.circular(15)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: Responsive.height(16, context),
                          fontFamily: 'DM Sans',
                          fontWeight: FontWeight.w600,
                          height: 1.50,
                        ),
                      ),
                      if (item.location != null && item.location!.isNotEmpty)
                        Text(
                          item.location!,
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: Responsive.height(12, context),
                            fontFamily: 'DM Sans',
                            fontWeight: FontWeight.w400,
                            letterSpacing: 0.38,
                          ),
                        ),
                      Text(
                        item.all_day
                            ? 'All Day'
                            : '${eventStartTimeString} - ${eventEndTimeString}',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: Responsive.height(12, context),
                          fontFamily: 'DM Sans',
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0.38,
                        ),
                      ),
                    ],
                  ),
                );
              })
            ],
          ),
      ],
    );
  }
}

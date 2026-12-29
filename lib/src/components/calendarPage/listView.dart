import 'package:flutter/material.dart';
import 'package:InstiApp/src/utils/responsive.dart';
import '../../api/model/calendar_item.dart';
import '../../api/response/calendar_feed_response.dart';
import 'eventsSectionWidget.dart';

class ListViewWidget extends StatefulWidget {
  final ScrollController? controller;
  final DateTime selectedDate;

  const ListViewWidget({
    Key? key,
    this.controller,
    required this.selectedDate,
  }) : super(key: key);

  @override
  State<ListViewWidget> createState() => _ListViewWidgetState();
}

class _ListViewWidgetState extends State<ListViewWidget> {
  late Future<CalendarFeedResponse?> _eventsFuture;

  @override
  void initState() {
    super.initState();
    _eventsFuture = _fetchMonth();
  }

  @override
  void didUpdateWidget(covariant ListViewWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!DateUtils.isSameMonth(oldWidget.selectedDate, widget.selectedDate)) {
      _eventsFuture = _fetchMonth();
    }
  }

  Future<CalendarFeedResponse?> _fetchMonth() {
    final date = widget.selectedDate;
    return fetchCalendarEvents(
      context,
      DateTime(date.year, date.month),
      DateTime(date.year, date.month + 1),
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
        return _buildList(context, snapshot.data!.items);
      },
    );
  }

  Widget _buildList(BuildContext context, List<CalendarItem> items) {
    final selected = widget.selectedDate;
    final daysInMonth = DateUtils.getDaysInMonth(selected.year, selected.month);
    final earlier = <Widget>[];
    final upcoming = <Widget>[];
    for (int i = 1; i <= daysInMonth; i++) {
      final day = DateTime(selected.year, selected.month, i);
      final events = items.where((item) => item.isOnDay(day)).toList();
      if (events.isEmpty && i != selected.day) continue;
      events.sort(CalendarItem.compareStartTime);
      final sections = i < selected.day ? earlier : upcoming;
      sections.add(DayEventsSection(
        day: day,
        dayItems: events,
        topMargin: i == selected.day ? 16 : 20,
      ));
    }

    // Anchor the selected day at offset zero, with earlier dates above it.
    final centerKey = ValueKey(selected);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: Responsive.width(16, context)),
      child: CustomScrollView(
        controller: widget.controller,
        center: centerKey,
        slivers: [
          SliverList.list(children: earlier.reversed.toList()),
          SliverList.list(key: centerKey, children: upcoming),
          SliverToBoxAdapter(
            child: SizedBox(height: Responsive.height(100, context)),
          ),
        ],
      ),
    );
  }
}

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
  final ScrollController _localController = ScrollController();
  bool _showScrollToTop = false;

  ScrollController get _scrollController =>
      widget.controller ?? _localController;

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

  @override
  void dispose() {
    _localController.dispose();
    super.dispose();
  }

  bool _onScrollUpdate(ScrollUpdateNotification notification) {
    if (notification.depth == 0) {
      final showButton = notification.metrics.extentBefore > 300;
      if (_showScrollToTop != showButton) {
        setState(() => _showScrollToTop = showButton);
      }
    }
    return false;
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;

    _scrollController.animateTo(
      _scrollController.position.minScrollExtent,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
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
    return Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding:
              EdgeInsets.symmetric(horizontal: Responsive.width(16, context)),
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: _onScrollUpdate,
            child: CustomScrollView(
              controller: _scrollController,
              center: centerKey,
              slivers: [
                // Measure earlier dates so scrolling to the top uses the full extent.
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: earlier,
                  ),
                ),
                SliverList.list(key: centerKey, children: upcoming),
                SliverToBoxAdapter(
                  child: SizedBox(height: Responsive.height(100, context)),
                ),
              ],
            ),
          ),
        ),
        if (_showScrollToTop)
          Positioned(
            right: 16,
            bottom: Responsive.height(32, context) +
                MediaQuery.paddingOf(context).bottom,
            child: FloatingActionButton(
              heroTag: null,
              mini: true,
              backgroundColor: const Color(0xFF306FDC),
              onPressed: _scrollToTop,
              child: const Icon(
                Icons.arrow_upward,
                color: Colors.white,
                semanticLabel: 'Scroll to top',
              ),
            ),
          ),
      ],
    );
  }
}

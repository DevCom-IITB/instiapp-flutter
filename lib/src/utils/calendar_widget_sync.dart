import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../api/model/user.dart';
import '../blocs/ia_bloc.dart';

class CalendarWidgetSync {
  CalendarWidgetSync(this._bloc);

  static const _channel = MethodChannel('instiapp/calendar_widget');
  static const _requestTimeout = Duration(seconds: 20);
  final InstiAppBloc _bloc;
  StreamSubscription<Session?>? _subscription;
  String? _account;
  bool _hasObservedSession = false;
  int _generation = 0;
  int? _refreshing;

  void start() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final sessions = _bloc.session;
    if (!sessions.hasValue) unawaited(_call<void>('clear'));
    _subscription = sessions.listen((session) {
      final id =
          session?.profileId ?? session?.user ?? session?.profile?.userID;
      final account =
          session?.sessionid?.isNotEmpty == true && id?.isNotEmpty == true
              ? id
              : null;
      if (_hasObservedSession && _account == account) return;
      _hasObservedSession = true;
      _account = account;
      _generation++;
      if (account == null) {
        unawaited(_call<void>('clear'));
      } else {
        unawaited(refresh());
      }
    });
  }

  Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (error) {
      debugPrint('Calendar widget $method failed: ${error.code}');
    } on MissingPluginException {
      // The native channel is only available in the Android app.
    }
    return null;
  }

  Future<void> refresh() async {
    final account = _account;
    final generation = _generation;
    if (account == null || _refreshing == generation) return;
    if (_bloc.getSessionIdHeader().isEmpty) return;
    _refreshing = generation;
    try {
      final installed = await _call<bool>('begin', account);
      if (installed != true || generation != _generation) return;

      final now = DateTime.now();
      final first = DateTime(now.year, now.month, now.day - now.weekday % 7);
      final end = DateTime(first.year, first.month, first.day + 14);
      final dateFormat = DateFormat('yyyy-MM-dd', 'en_US');
      final response = await _bloc
          .loadCalendarRange(first, end, freshSnapshot: true)
          .timeout(_requestTimeout);
      if (generation != _generation) return;

      String displayTime(DateTime time) =>
          DateFormat(time.minute == 0 ? 'h a' : 'h:mm a', 'en_US').format(time);

      final days = <String, List<Map<String, String>>>{};
      for (var offset = 0; offset < 14; offset++) {
        final day = DateTime(first.year, first.month, first.day + offset);
        final items = response.items.where((item) => item.isOnDay(day)).toList()
          ..sort((a, b) {
            if (a.all_day != b.all_day) return a.all_day ? -1 : 1;
            return (DateTime.tryParse(a.startTime) ?? day)
                .compareTo(DateTime.tryParse(b.startTime) ?? day);
          });
        final rows = <Map<String, String>>[];
        for (final item in items) {
          final start = DateTime.tryParse(item.startTime);
          final finish = DateTime.tryParse(item.endTime);
          if (start == null || finish == null) continue;
          rows.add({
            'title': item.title,
            'time': item.all_day
                ? 'All day'
                : '${displayTime(start.toLocal())} – ${displayTime(finish.toLocal())}',
          });
        }
        days[dateFormat.format(day)] = rows;
      }
      await _call<void>('publish', {
        'account': account,
        'days': jsonEncode(days),
      });
    } catch (error) {
      debugPrint('Calendar widget feed refresh failed: ${error.runtimeType}');
    } finally {
      if (generation == _generation) {
        await _call<void>('finish', account);
      }
      if (_refreshing == generation) _refreshing = null;
    }
  }

  void dispose() {
    _generation++;
    unawaited(_subscription?.cancel());
  }
}

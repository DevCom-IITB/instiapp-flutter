import 'dart:collection';

import 'package:InstiApp/src/blocs/ia_bloc.dart';
import 'package:flutter/material.dart';
import 'package:rxdart/rxdart.dart';

class MNavigatorObserver extends NavigatorObserver {
  InstiAppBloc bloc;

  static Map<String, String> routeToName = {
    "/placeblog": "Placement Blog",
    "/trainblog": "Internship Blog",
    "/feed": "Feed",
    "/quicklinks": "Quick Links",
    "/explore": "Explore",
    "/map": "Map",
    "/notifications": "Notifications",
    "/groups": "Groups",
    "/buynsell": "Buy and Sell",
    "n/a": "",
  };

  String startsWith(String routeName) {
    if (routeName.startsWith("/event/")) {
      return "Event";
    } else if (routeName.startsWith("/body/")) {
      return "Body";
    } else if (routeName.startsWith("/user/")) {
      return "User";
    }
    return "";
  }

  Queue<String> navStack = Queue<String>();
  MNavigatorObserver(this.bloc);

  ValueStream<String?> get secondTopRouteName =>
      _secondTopRouteNameSubject.stream;
  final _secondTopRouteNameSubject = BehaviorSubject<String?>();

  @override
  void didPush(Route route, Route? previousRoute) {
    navStack.addLast(route.settings.name ?? "n/a");
    try {
      var el = navStack.elementAt(navStack.length - 2);
      _secondTopRouteNameSubject.add(routeToName[el] ?? startsWith(el));
    } catch (e) {
      _secondTopRouteNameSubject.add("");
    }
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    try {
      navStack.removeLast();
    } catch (e) {}
    try {
      var el = navStack.elementAt(navStack.length - 2);
      _secondTopRouteNameSubject.add(routeToName[el] ?? startsWith(el));
    } catch (e) {
      _secondTopRouteNameSubject.add("");
    }
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    try {
      navStack.removeLast();
    } catch (e) {}
    navStack.addLast(newRoute?.settings.name ?? "n/a");
    try {
      var el = navStack.elementAt(navStack.length - 2);
      _secondTopRouteNameSubject.add(routeToName[el] ?? startsWith(el));
    } catch (e) {
      _secondTopRouteNameSubject.add("");
    }
  }

  @override
  void didStartUserGesture(Route route, Route? previousRoute) {
    _secondTopRouteNameSubject.add(null);
  }

  @override
  void didStopUserGesture() {
    try {
      var el = navStack.elementAt(navStack.length - 2);
      _secondTopRouteNameSubject.add(routeToName[el] ?? startsWith(el));
    } catch (e) {
      _secondTopRouteNameSubject.add("");
    }
  }
}

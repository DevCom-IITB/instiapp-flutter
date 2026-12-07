import 'package:InstiApp/main.dart';
import 'package:InstiApp/src/api/model/rich_notification.dart';
import 'package:InstiApp/src/blocs/ia_bloc.dart';
import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:jaguar/utils/string/string.dart';
import 'package:url_launcher/url_launcher.dart';

/// Arguments to route from notification screen.
/// Typically used with notification buttons
///
/// [key] is the one among [ActionKeys]
/// [notif] is the notification object
class NotificationRouteArguments {
  /// Action key used to detect the argument
  String key;

  /// Notification object
  RichNotification notif;

  NotificationRouteArguments(this.key, this.notif);
}

/// List of notification channels used in the app
List<NotificationChannel> notifChannels = [
  NotificationChannel(
    channelGroupKey: NotificationGroups.MISCELLANEOUS_GROUP,
    channelKey: NotificationChannels.MISCELLANEOUS_CHANNEL,
    channelName: 'Miscellaneous',
    channelDescription: 'Miscellaneous notifications from InstiApp',
    defaultColor: Color(0xFF9D50DD),
    ledColor: Colors.blue,
    importance: NotificationImportance.High,
  ),
  NotificationChannel(
    channelGroupKey: NotificationGroups.BLOG,
    channelKey: NotificationChannels.PLACEMENT,
    channelName: 'Placement blog',
    channelDescription: 'Placement blog notifications from InstiApp',
    defaultColor: Color(0xFF9D50DD),
    ledColor: Colors.blue,
    importance: NotificationImportance.Max,
  ),
  NotificationChannel(
    channelGroupKey: NotificationGroups.BLOG,
    channelKey: NotificationChannels.INTERNSHIP,
    channelName: 'Internship blog',
    channelDescription: 'Internship blog notifications from InstiApp',
    defaultColor: Color(0xFF9D50DD),
    ledColor: Colors.blue,
    importance: NotificationImportance.Max,
  ),
  NotificationChannel(
    channelGroupKey: NotificationGroups.BLOG,
    channelKey: NotificationChannels.EXTERNAL,
    channelName: 'External blog',
    channelDescription: 'External blog notifications from InstiApp',
    defaultColor: Color(0xFF9D50DD),
    ledColor: Colors.blue,
    importance: NotificationImportance.Max,
  ),
  NotificationChannel(
    channelGroupKey: NotificationGroups.NEWS,
    channelKey: NotificationChannels.NEWS,
    channelName: 'News',
    channelDescription: 'News notifications from InstiApp',
    defaultColor: Color(0xFF9D50DD),
    ledColor: Colors.blue,
    importance: NotificationImportance.Max,
  ),
  NotificationChannel(
    channelGroupKey: NotificationGroups.EVENT,
    channelKey: NotificationChannels.EVENT,
    channelName: 'Events',
    channelDescription: 'Event notifications from InstiApp',
    defaultColor: Color(0xFF9D50DD),
    ledColor: Colors.blue,
    importance: NotificationImportance.Max,
  ),
  NotificationChannel(
    channelGroupKey: NotificationGroups.COMMUNITY,
    channelKey: NotificationChannels.COMMUNITY,
    channelName: 'Community',
    channelDescription: 'Community notifications from InstiApp',
    defaultColor: Color(0xFF9D50DD),
    ledColor: Colors.blue,
    importance: NotificationImportance.Max,
  ),
  NotificationChannel(
    channelGroupKey: NotificationGroups.COMMUNITY,
    channelKey: NotificationChannels.COMMUNITYPOST,
    channelName: 'Community Post',
    channelDescription: 'Communitypost notifications from InstiApp',
    defaultColor: Color(0xFF9D50DD),
    ledColor: Colors.blue,
    importance: NotificationImportance.Max,
  ),
  NotificationChannel(
    channelGroupKey: NotificationGroups.COMMUNITY,
    channelKey: NotificationChannels.COMMUNITYPOSTUSERREACTION,
    channelName: 'Community Post Reaction',
    channelDescription: 'Communitypostuserreaction notifications from InstiApp',
    defaultColor: Color(0xFF9D50DD),
    ledColor: Colors.blue,
    importance: NotificationImportance.Max,
  ),
];

/// List of channel groups used in the app
List<NotificationChannelGroup> notifGroups = [
  NotificationChannelGroup(
    channelGroupKey: NotificationGroups.MISCELLANEOUS_GROUP,
    channelGroupName: 'Miscellaneous',
  ),
  NotificationChannelGroup(
    channelGroupKey: NotificationGroups.BLOG,
    channelGroupName: 'Blogs',
  ),
  NotificationChannelGroup(
    channelGroupKey: NotificationGroups.NEWS,
    channelGroupName: 'News',
  ),
  NotificationChannelGroup(
    channelGroupKey: NotificationGroups.COMMUNITY,
    channelGroupName: 'Community',
  ),
  NotificationChannelGroup(
    channelGroupKey: NotificationGroups.EVENT,
    channelGroupName: 'Events',
  ),
];

/// Action keys for notification actions
class ActionKeys {
  static const String ADD_TO_CALENDAR = "ADD_TO_CALENDAR";
  static const String LIKE_REACT = "LIKE_REACT";
  static const String OPEN_BROWSER = "OPEN_BROWSER";
  static const String CHECKOUT = "CHECKOUT";
}

/// Channels used in the app
class NotificationChannels {
  static const String MISCELLANEOUS_CHANNEL = "misc_channel";
  static const String PLACEMENT = "placement_channel";
  static const String INTERNSHIP = "internship_channel";
  static const String COMMUNITY = "community_channel";
  static const String COMMUNITYPOST = "communitypost_channel";
  static const String COMMUNITYPOSTUSERREACTION =
      "communitypostuserreaction_channel";
  static const String EXTERNAL = "external_channel";
  static const String NEWS = "news_channel";
  static const String EVENT = "events_channel";
}

/// Channel groups used in the app
class NotificationGroups {
  static const String MISCELLANEOUS_GROUP = "misc_group";
  static const String BLOG = "blog_group";
  static const String NEWS = "news_group";
  static const String EVENT = "events_group";
  static const String COMMUNITY = "community_group";
}

/// Type of notification to handle
class NotificationType {
  static const String BLOG = "blogentry";
  static const String PLACEMENT = "placement";
  static const String INTERNSHIP = "internship";
  static const String COMMUNITY = "community";
  static const String COMMUNITYPOST = "communitypost";
  static const String COMMUNITYPOSTUSERREACTION = "communitypostuserreaction";
  static const String BODY = "body";
  static const String EVENT = "event";
  static const String USER = "userprofile";
  static const String NEWS = "newsentry";
  static const String COMPLAINTS = "complaintcomment";
  static const String QUERY = "unresolvedquery";
  static const String EXTERNAL = "externalblogentry";
}

class NotificationController {
  @pragma("vm:entry-point")
  static Future<void> onNotificationCreatedMethod(
      ReceivedNotification receivedNotification) async {}

  @pragma("vm:entry-point")
  static Future<void> onNotificationDisplayedMethod(
      ReceivedNotification receivedNotification) async {}

  @pragma("vm:entry-point")
  static Future<void> onDismissActionReceivedMethod(
      ReceivedAction receivedAction) async {}

  @pragma("vm:entry-point")
  static Future<void> onActionReceivedMethod(
      ReceivedAction receivedAction) async {
    if (receivedAction.payload != null) {
      RichNotification notif =
          RichNotification.fromJson(receivedAction.payload!);
      String routeName = routeFromNotification(notif);
      String actionKey = receivedAction.buttonKeyPressed;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigateFromNotification(
          routeName,
          NotificationRouteArguments(actionKey, notif),
        );
      });

      // Handle "Open Browser" action
      if (actionKey == ActionKeys.OPEN_BROWSER) {
        if (notif.notificationExtra != null) {
          Uri uri = Uri.parse(notif.notificationExtra!);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri);
          }
        }
      }
    }
  }
}

RichNotification _richNotificationFromRemoteMessage(RemoteMessage message) {
  final payload = Map<String, dynamic>.from(message.data);
  final notification = message.notification;

  if (notification != null) {
    payload.putIfAbsent("title", () => notification.title ?? "");
    payload.putIfAbsent("verb", () => notification.body ?? "");
  }

  return RichNotification.fromJson(payload);
}

void _handleFcmNotificationTap(RemoteMessage message) {
  final notif = _richNotificationFromRemoteMessage(message);
  final routeName = routeFromNotification(notif);

  WidgetsBinding.instance.addPostFrameCallback((_) {
    _navigateFromNotification(
      routeName,
      NotificationRouteArguments("", notif),
    );
  });
}

void _navigateFromNotification(
  String routeName,
  NotificationRouteArguments arguments,
) {
  final navigator = navigatorKey.currentState;
  if (navigator == null) return;

  if (routeName == "/placeblog" || routeName == "/trainblog") {
    navigator.pushNamedAndRemoveUntil("/feed", (route) => false);
    navigator.pushNamed(routeName, arguments: arguments);
    return;
  }

  navigator.pushReplacementNamed(routeName, arguments: arguments);
}

/// Gives the route to navigate to from a notification
String routeFromNotification(RichNotification fromMap) {
  // Navigating to correct page
  return {
        NotificationType.BLOG:
            fromMap.notificationExtra?.contains("/internship") ?? false
                ? "/trainblog"
                : "/placeblog",
        NotificationType.PLACEMENT: "/placeblog",
        NotificationType.COMMUNITY:
            "/group/${fromMap.notificationObjectID ?? ""}",
        NotificationType.COMMUNITYPOST:
            "/communitypost/${fromMap.notificationObjectID ?? ""}",
        NotificationType.COMMUNITYPOSTUSERREACTION: "/groups",
        NotificationType.INTERNSHIP: "/trainblog",
        NotificationType.BODY: "/body/${fromMap.notificationObjectID ?? ""}",
        NotificationType.EVENT: "/event/${fromMap.notificationObjectID ?? ""}",
        NotificationType.USER: "/user/${fromMap.notificationObjectID ?? ""}",
        NotificationType.NEWS: "/news",
        NotificationType.COMPLAINTS:
            "/complaint/${fromMap.notificationExtra ?? ""}?reload=true",
        NotificationType.QUERY: "/query",
        NotificationType.EXTERNAL: "/externalblog",
      }[fromMap.notificationType] ??
      "/";
}

/// Setup notifications with awesome notifications
///
/// [context] is the [BuildContext] of the app
/// [bloc] is the instance of [InstiAppBloc] used in the app
/// [_navigatorKey] is the [GlobalKey] of the [Navigator] used in the app
bool _firebaseMessagingListenersAttached = false;

void setupNotifications(BuildContext context, InstiAppBloc bloc) async {
  if (!_firebaseMessagingListenersAttached) {
    _firebaseMessagingListenersAttached = true;

    await AwesomeNotifications().setListeners(
      onActionReceivedMethod: NotificationController.onActionReceivedMethod,
      onNotificationCreatedMethod:
          NotificationController.onNotificationCreatedMethod,
      onNotificationDisplayedMethod:
          NotificationController.onNotificationDisplayedMethod,
      onDismissActionReceivedMethod:
          NotificationController.onDismissActionReceivedMethod,
    );

    FirebaseMessaging.onMessage.listen((message) async {
      try {
        await sendMessage(message);
      } catch (error, stackTrace) {
        debugPrint('Failed to show foreground notification: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen(
      _handleFcmNotificationTap,
    );

    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) {
        _handleFcmNotificationTap(message);
      }
    });
  }
}

void requestNotificationPermission(
    BuildContext context, InstiAppBloc bloc) async {
  AwesomeNotifications().isNotificationAllowed().then(
    (isAllowed) {
      if (!isAllowed) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Allow Notifications'),
            content: Text('Our app would like to send you notifications'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  bloc.updateNotificationPermission(false);
                },
                child: Text(
                  'Don\'t Allow',
                  style: TextStyle(color: Colors.grey, fontSize: 18),
                ),
              ),
              TextButton(
                onPressed: () => AwesomeNotifications()
                    .requestPermissionToSendNotifications()
                    .then(
                  (bool permitted) {
                    Navigator.pop(context);
                    bloc.updateNotificationPermission(permitted);
                  },
                ),
                child: Text(
                  'Allow',
                  style: TextStyle(
                    color: Colors.teal,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      }
    },
  );
}

/// Send a notification to the user
///
/// [message] is the message recieved from firebase
Future<void> sendMessage(RemoteMessage message) async {
  final payload = Map<String, dynamic>.from(message.data);
  final notification = message.notification;

  if (notification != null) {
    payload.putIfAbsent("title", () => notification.title ?? "");
    payload.putIfAbsent("verb", () => notification.body ?? "");
    payload.putIfAbsent("large_content", () => notification.body ?? "");

    final imageUrl =
        notification.android?.imageUrl ?? notification.apple?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      payload.putIfAbsent("image_url", () => imageUrl);
    }
  }

  RichNotification notif = RichNotification.fromJson(payload);

  if ((notif.notificationTitle == null || notif.notificationTitle!.isEmpty) &&
      notification?.title != null) {
    notif.notificationTitle = notification!.title;
  }
  if ((notif.notificationVerb == null || notif.notificationVerb!.isEmpty) &&
      notification?.body != null) {
    notif.notificationVerb = notification!.body;
  }

  // change notification type for blogs.
  if (notif.notificationType == NotificationType.BLOG) {
    if (notif.notificationExtra?.contains("/internship") ?? false) {
      notif.notificationType = NotificationType.INTERNSHIP;
    } else {
      notif.notificationType = NotificationType.PLACEMENT;
    }
  }

  // iOS already shows the system FCM notification; creating one here would show it twice.
  if (defaultTargetPlatform != TargetPlatform.iOS) {
    await createNotification(notif);
  }
}

/// Create a notification
Future<void> createNotification(RichNotification notif) async {
  await AwesomeNotifications().createNotification(
    content: getNotificationContent(notif),
    actionButtons: getActionButtons(notif),
  );
}

/// Get the content of the notification
NotificationContent getNotificationContent(RichNotification notif) {
  // Modulo by the max 32-bit integer (2,147,483,647) to ensure it fits
  int id = stringToInt(notif.notificationID ?? "") ??
      (DateTime.now().millisecondsSinceEpoch % 2147483647);

  /// Get the channel name to which the notification should be sent
  String getChannelKey(RichNotification notif) {
    switch (notif.notificationType) {
      case NotificationType.PLACEMENT:
        return NotificationChannels.PLACEMENT;
      case NotificationType.INTERNSHIP:
        return NotificationChannels.INTERNSHIP;
      case NotificationType.COMMUNITY:
        return NotificationChannels.COMMUNITY;
      case NotificationType.COMMUNITYPOST:
        return NotificationChannels.COMMUNITYPOST;
      case NotificationType.COMMUNITYPOSTUSERREACTION:
        return NotificationChannels.COMMUNITYPOSTUSERREACTION;
      case NotificationType.NEWS:
        return NotificationChannels.NEWS;
      case NotificationType.EVENT:
        return NotificationChannels.EVENT;
      case NotificationType.EXTERNAL:
        return NotificationChannels.EXTERNAL;
      default:
        return NotificationChannels.MISCELLANEOUS_CHANNEL;
    }
  }

  return NotificationContent(
    id: id,
    channelKey: getChannelKey(notif),
    title: notif.notificationTitle ?? "New notification from InstiApp!",
    body: notif.notificationVerb,
    bigPicture: notif.notificationImage,
    largeIcon: notif.notificationImage,
    hideLargeIconOnExpand: true,
    color: Colors.blue,
    payload: {
      "extra": notif.notificationExtra ?? "",
      "id": notif.notificationObjectID ?? "",
      "type": notif.notificationType ?? "",
      "notification_id": notif.notificationID ?? "",
    },
    backgroundColor: Colors.blue,
    notificationLayout: notif.notificationImage != null
        ? NotificationLayout.BigPicture
        : NotificationLayout.Default,
  );
}

/// Get the action buttons of the notification
List<NotificationActionButton>? getActionButtons(RichNotification notif) {
  switch (notif.notificationType) {
    case NotificationType.EVENT:
      return [
        NotificationActionButton(
          key: ActionKeys.CHECKOUT,
          label: 'Check it out',
        ),
        NotificationActionButton(
          key: ActionKeys.ADD_TO_CALENDAR,
          label: 'Add to Calendar',
        ),
      ];
    case NotificationType.NEWS:
      return [
        NotificationActionButton(
          key: ActionKeys.OPEN_BROWSER,
          label: 'Check it out',
        ),
        NotificationActionButton(
          key: ActionKeys.LIKE_REACT,
          label: 'Like/React',
        ),
      ];
    default:
      return null;
  }
}

/// Remember to dispose the notification sink when app is closed
void disposeNotification() {
  // AwesomeNotifications().actionSink.close();
}

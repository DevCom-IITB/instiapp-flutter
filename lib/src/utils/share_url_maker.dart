import 'package:InstiApp/src/api/model/body.dart';
import 'package:InstiApp/src/api/model/community.dart';
import 'package:InstiApp/src/api/model/communityPost.dart';
import 'package:InstiApp/src/api/model/event.dart';

class ShareURLMaker {
  // static final String webHost = "http://10.105.177.150/";
  static final String webHost = "https://www.insti.app/";

  static String getEventURL(Event event) {
    return webHost + "event/" + event.eventStrID!;
  }

  static String getBodyURL(Body body) {
    return webHost + "org/" + body.bodyStrID!;
  }

  static String getCommunityURL(Community community) {
    return webHost + "group-feed/" + community.strId!;
  }

  static String getCommunityPostURL(CommunityPost communityPost) {
    return webHost + "view-post/" + communityPost.communityPostStrId!;
  }
}

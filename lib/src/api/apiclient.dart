import 'dart:async';
import 'dart:io';
import 'package:InstiApp/src/api/model/body.dart';
import 'package:InstiApp/src/api/model/blog_api.dart';
import 'package:InstiApp/src/api/model/buynsellPost.dart';
import 'package:InstiApp/src/api/model/buynsellPostsPage.dart';
import 'package:InstiApp/src/api/model/calendar_body.dart';
import 'package:InstiApp/src/api/model/community.dart';
import 'package:InstiApp/src/api/model/communityPost.dart';
import 'package:InstiApp/src/api/model/event.dart';
import 'package:InstiApp/src/api/model/lostandfoundPost.dart';
import 'package:InstiApp/src/api/model/mess.dart';
import 'package:InstiApp/src/api/model/mess_menu_last_updated.dart';
import 'package:InstiApp/src/api/model/notification.dart';
import 'package:InstiApp/src/api/model/post.dart';
import 'package:InstiApp/src/api/model/user.dart';
import 'package:InstiApp/src/api/request/action_community_post_request.dart';
import 'package:InstiApp/src/api/request/postFAQ_request.dart';
import 'package:InstiApp/src/api/request/update_community_post_request.dart';
import 'package:InstiApp/src/api/request/user_fcm_patch_request.dart';
import 'package:InstiApp/src/api/response/alumni_login_response.dart';
import 'package:InstiApp/src/api/response/community_post_list_response.dart';
import 'package:InstiApp/src/api/response/explore_response.dart';
import 'package:InstiApp/src/api/response/image_upload_response.dart';
import 'package:InstiApp/src/api/response/news_feed_response.dart';
import 'package:InstiApp/src/api/response/calendar_feed_response.dart';
import 'package:InstiApp/src/api/response/calendar_preference_response.dart';
import 'package:InstiApp/src/api/response/popup_notification_response.dart';
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart' as rt;

import 'model/resobin_course.dart';
import 'model/calendar_body_preference.dart';

part 'apiclient.g.dart';

// @rt.RestApi(baseUrl: "http://10.195.160.117/api")
// @rt.RestApi(baseUrl: "https://035b-2401-4900-aa02-ddb0-5df9-3d94-6b84-937f.ngrok-free.app/api")
@rt.RestApi(baseUrl: "https://gymkhana.iitb.ac.in/instiapp/api")
abstract class InstiAppApi {
  factory InstiAppApi(Dio dio, {String baseUrl}) = _InstiAppApi;

  @rt.GET("/mess")
  Future<List<Hostel>> getHostelMess();

  @rt.GET("/menu-last-updated/{hostel}")
  Future<MessMenuLastUpdated> getMessMenuLastUpdated(
    @rt.Path("hostel") String hostel,
  );

  @rt.GET("/popup-notification/")
  Future<List<PopupNotificationResponse>> getPopupNotifications(
    @rt.Header("Cookie") String sessionID,
  );

  @rt.PATCH("/popup-notification/{popupId}/mark-as-read/")
  Future<void> markPopupAsRead(
    @rt.Header("Cookie") String sessionId,
    @rt.Path("popupId") int popupId,
  );

  @rt.GET("/login")
  Future<Session> login(
      @rt.Query('code') String code, @rt.Query('redir') String redir);
  @rt.GET("/alumniLogin")
  Future<AlumniLoginResponse> AlumniLogin(
    @rt.Query("ldap") String ldap,
  );

  @rt.GET("/alumniOTP")
  Future<AlumniLoginResponse> AlumniOTP(
    @rt.Query("ldap") String ldap,
    @rt.Query("otp") String otp,
  );

  @rt.GET("/resendAlumniOTP")
  Future<AlumniLoginResponse> ResendAlumniOTP(
    @rt.Query("ldap") String ldap,
  );

  @rt.GET("/placement-blog")
  Future<List<PlacementBlogPost>> getPlacementBlogFeed(
      @rt.Header("Cookie") String sessionId,
      @rt.Query("from") int from,
      @rt.Query("num") int number,
      @rt.Query("query") String query);

  @rt.GET("/placementblogs/filters/")
  Future<BlogFiltersResponse> getPlacementBlogFilters(
      @rt.Header("Cookie") String sessionId);

  @rt.GET("/placementblogs/posts/")
  Future<BlogPostsPage> getPlacementBlogPosts(
      @rt.Header("Cookie") String sessionId,
      @rt.Queries() Map<String, dynamic> query);

  @rt.GET("/placementblogs/threads/")
  Future<BlogThreadsPage> getPlacementBlogThreads(
      @rt.Header("Cookie") String sessionId,
      @rt.Queries() Map<String, dynamic> query);

  @rt.GET("/internship/filters/")
  Future<BlogFiltersResponse> getInternshipBlogFilters(
      @rt.Header("Cookie") String sessionId);

  @rt.GET("/internship/posts/")
  Future<BlogPostsPage> getInternshipBlogPosts(
      @rt.Header("Cookie") String sessionId,
      @rt.Queries() Map<String, dynamic> query);

  @rt.GET("/internship/threads/")
  Future<BlogThreadsPage> getInternshipBlogThreads(
      @rt.Header("Cookie") String sessionId,
      @rt.Queries() Map<String, dynamic> query);

  @rt.GET("/external-blog")
  Future<List<ExternalBlogPost>> getExternalBlogFeed(
      @rt.Header("Cookie") String sessionId,
      @rt.Query("from") int from,
      @rt.Query("num") int number,
      @rt.Query("query") String query);

  @rt.GET("/training-blog")
  Future<List<TrainingBlogPost>> getTrainingBlogFeed(
      @rt.Header("Cookie") String sessionID,
      @rt.Query("from") int from,
      @rt.Query("num") int num,
      @rt.Query("query") String query);

  // Events
  @rt.GET("/events/{uuid}")
  Future<Event> getEvent(
      @rt.Header("Cookie") String sessionId, @rt.Path() String uuid);

  @rt.GET("/events")
  Future<NewsFeedResponse> getNewsFeed(@rt.Header("Cookie") String sessionId);

  // Venues

  // Users
  @rt.GET("/users/{uuid}")
  Future<User> getUser(
      @rt.Header("Cookie") String sessionId, @rt.Path() String uuid);

  // Bodies
  @rt.GET("/bodies/{uuid}")
  Future<Body> getBody(
      @rt.Header("Cookie") String sessionId, @rt.Path() String uuid);

  @rt.GET("/bodies")
  Future<List<Body>> getAllBodies(@rt.Header("Cookie") String sessionId);

  @rt.GET("/bodies/{bodyID}/follow")
  Future<void> updateBodyFollowing(@rt.Header("Cookie") String sessionID,
      @rt.Path("bodyID") String eventID, @rt.Query("action") int action);

  // Image upload
  @rt.POST("/upload")
  @rt.MultiPart()
  Future<ImageUploadResponse> uploadImage(@rt.Header("Cookie") String sessionID,
      @rt.Part(name: "picture") File file);

  // @rt.POST("/upload")
  // @rt.MultiPart()
  // Future<ImageUploadResponse> uploadDocument(
  //     @rt.Header("Cookie") String sessionID,
  //     @rt.Part() File document
  //     );

  // My data
  @rt.GET("/user-me")
  Future<User> getUserMe(@rt.Header("Cookie") String sessionID);

  @rt.GET("/user-me/ues/{eventID}")
  Future<void> updateUserEventStatus(@rt.Header("Cookie") String sessionID,
      @rt.Path() String eventID, @rt.Query("status") int status);

  @rt.PATCH("/user-me")
  Future<User> patchFCMUserMe(@rt.Header("Cookie") String sessionID,
      @rt.Body() UserFCMPatchRequest userFCMPatchRequest);

  @rt.GET("/news")
  Future<List<NewsArticle>> getNews(
      @rt.Header("Cookie") String sessionID,
      @rt.Query("from") int from,
      @rt.Query("num") int num,
      @rt.Query("query") String query);

  @rt.GET("/notifications")
  Future<List<Notification>> getNotifications(
      @rt.Header("Cookie") String sessionID);

  @rt.GET("/notifications/read/{notificationID}")
  Future<void> markNotificationRead(
      @rt.Header("Cookie") String sessionID, @rt.Path() String notificationID);

  @rt.GET("/logout")
  Future<void> logout(@rt.Header("Cookie") String sessionID);

  // Explore search
  @rt.GET("/search")
  Future<ExploreResponse> search(
      @rt.Header("Cookie") String sessionID, @rt.Query("query") String query);

  // Venter

  @rt.GET("/query")
  Future<List<Query>> getQueries(
      @rt.Header("Cookie") String sessionID,
      // @QueryParam("from") int from,
      // @QueryParam("num") int num,
      @rt.Query("query") String query,
      @rt.Query("category") String category);

  @rt.POST("/query/add")
  Future<void> postFAQ(
      @rt.Header("Cookie") String sessionId, @rt.Body() PostFAQRequest request);

  @rt.GET("/communities")
  Future<List<Community>> getCommunities(@rt.Header("Cookie") String sessionId);

  @rt.GET("/communities/{id}")
  Future<Community> getCommunity(
      @rt.Header("Cookie") String sessionId, @rt.Path() String id);

  @rt.GET("/communityposts")
  Future<CommunityPostListResponse> getCommunityPosts(
      @rt.Header("Cookie") String sessionId,
      @rt.Query("status") int? status,
      @rt.Query("query") String query,
      @rt.Query("community") String id);

  @rt.GET("/communityposts/{id}")
  Future<CommunityPost> getCommunityPost(
      @rt.Header("Cookie") String sessionId, @rt.Path() String id);

  @rt.POST("/communityposts")
  Future<void> createCommunityPost(
      @rt.Header("Cookie") String sessionId, @rt.Body() CommunityPost post);

  @rt.PUT("/communityposts/{id}")
  Future<void> updateCommunityPost(
    @rt.Header("Cookie") String sessionId,
    @rt.Path() String id,
    @rt.Body() CommunityPost post,
  );

  @rt.PUT("/communityposts/{action}/{id}")
  Future<void> updateCommunityPostAction(
      @rt.Header("Cookie") String sessionId,
      @rt.Path() String id,
      @rt.Path() String action,
      @rt.Body() ActionCommunityPostRequest data);

  @rt.PUT("/communityposts/moderator/{id}")
  Future<void> updateCommunityPostStatus(@rt.Header("Cookie") String sessionId,
      @rt.Path() String id, @rt.Body() UpdateCommunityPostRequest data);

  @rt.GET("/user-me/ucpr/{postID}")
  Future<void> updateUserCommunityPostReaction(
      @rt.Header("Cookie") String sessionID,
      @rt.Path() String postID,
      @rt.Query("reaction") int reaction);

  @rt.POST("/communities/poll/{pollID}")
  Future<PollVoteResponse> voteOnPoll(@rt.Header("Cookie") String sessionID,
      @rt.Path() String pollID, @rt.Body() Map<String, List<String>> body);

//Buy & Sell
  // Paginated variant backed by /buy/v2/products (page size is fixed at
  // 20 server-side, see BuyAndSellViewSet.list_v2). `page` is 0-indexed.
  // `query` maps to the `query` GET param read by helpers.misc.query_search
  // -- the backend ignores it (returns everything) if shorter than 3
  // chars, so keep that threshold in mind client-side too.
  @rt.GET('/buy/v2/products')
  Future<BuynSellPostsPage> getBuynSellPostsPage(
      @rt.Header("Cookie") String sessionId, @rt.Query('page') int page,
      {@rt.Query('all') bool showAll = true, @rt.Query('query') String? query});

  @rt.GET('/buy/products/{id}')
  Future<BuynSellPost> getBuynSellPost(
      @rt.Header("Cookie") String sessionId, @rt.Path() String id);

  @rt.DELETE('/buy/products/{id}')
  Future<BuynSellPost?> deleteBuynSellPost(
      @rt.Header("Cookie") String sessionId, @rt.Path() String id);

  @rt.PUT('/buy/products/{id}')
  Future<BuynSellPost> updateBuynSellPost(@rt.Header("Cookie") String sessionId,
      @rt.Path() String id, @rt.Body() BuynSellPost post);

  @rt.POST("/buy/products")
  Future<BuynSellPost> createBuynSellPost(
      @rt.Header("Cookie") String sessionId, @rt.Body() BuynSellPost post);

  @rt.POST('/buy/products/{id}/sold')
  Future<BuynSellPost> markBuynSellPostAsSold(
      @rt.Header("Cookie") String sessionId, @rt.Path() String id);

  //Lost & Found

  @rt.GET('/lnf/products/{id}')
  Future<LostAndFoundPost> getLostAndFoundPost(
      @rt.Header("Cookie") String sessionId, @rt.Path() String id);

  // Resobin Calendar Daily Schedule Endpoint
  @rt.GET("https://resobin.gymkhana.iitb.ac.in/api/todays-schedule/{roll_no}/")
  Future<List<ResobinCourse>> getResobinSchedule(
    @rt.Path("roll_no") String rollNo,
    @rt.Header("X-API-Key") String apiKey,
  );

  // Calendar Endpoints

  @rt.GET('/calendar/feed/')
  Future<CalendarFeedResponse> getCalendarFeed(
    @rt.Header("Cookie") String sessionId,
    @rt.Query('start') String start,
    @rt.Query('end') String end,
    @rt.Query('tz') String tz,
  );

  @rt.GET('/calendar/preferences/')
  Future<List<CalendarPreferencesResponse>> getCalendarPreferences(
    @rt.Header("Cookie") String sessionId,
  );

  @rt.PATCH('/calendar/preferences/')
  Future<List<CalendarPreferencesResponse>> updateCalendarPreferences(
    @rt.Header("Cookie") String sessionId,
    @rt.Body() CalendarPreferencesResponse preferences,
  );

  @rt.GET('/calendar/preferences/bodies/')
  Future<List<CalendarBodyPreference>> getCalendarPrefBodies(
    @rt.Header("Cookie") String sessionId,
  );

  @rt.PATCH('/calendar/preferences/bodies/{id}/')
  Future<CalendarBodyPreference> updateCalendarPrefBody(
    @rt.Header("Cookie") String sessionId,
    @rt.Path("id") String id,
    @rt.Body() CalendarBodyPreference body,
  );

  @rt.GET('/calendar/shared/')
  Future<List<CalendarBody>> getCalendarShared(
    @rt.Header("Cookie") String sessionId,
  );

//  response
// {
//   "id":"d67f9ff0-d34a-45ec-9edd-e073c3765678",
//    "name":"IIT Bombay Academic Calendar 2025-26",
//    "slug":"iitb-academic-2025-26",
//    "description":"Official academic calendar",
//    "color":"#E53935",
//    "is_public":true,
//    "is_active":true,
//    "created_at":"2026-05-21T23:40:56.986943+05:30",
//    "updated_at":"2026-05-21T23:40:56.986943+05:30",
//    "upcoming_events":[]
// }

  @rt.POST('/calendar/shared/{slug}/subscribe/')
  Future<void> subscribeToSharedCalendar(
    @rt.Header("Cookie") String sessionId,
    @rt.Path() String slug,
  );

  @rt.POST('/calendar/shared/{slug}/unsubscribe/')
  Future<void> unsubscribeFromSharedCalendar(
    @rt.Header("Cookie") String sessionId,
    @rt.Path() String slug,
  );

  @rt.PATCH('/calendar/shared/{slug}/toggle/')
  Future<void> toggleSharedCalendar(
    @rt.Header("Cookie") String sessionId,
    @rt.Path("slug") String slug,
    @rt.Body() Map<String, dynamic> body,
  );
}

import 'dart:async';
import 'dart:collection';

import 'package:InstiApp/constants.dart';
import 'package:InstiApp/src/routes/newCalendarPage.dart';
import 'package:InstiApp/src/routes/explorepage.dart';
import 'package:InstiApp/src/api/model/mess.dart';
import 'package:InstiApp/src/api/model/mess_menu_last_updated.dart';
import 'package:InstiApp/src/api/apiclient.dart';
import 'package:InstiApp/src/bloc_provider.dart';
import 'package:InstiApp/src/routes/qr_encryption.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_dash/flutter_dash.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import "notificationspage.dart";
import 'feedpage.dart';

import 'package:InstiApp/src/routes/userpage.dart';
import 'package:InstiApp/src/api/model/user.dart';
import 'package:InstiApp/src/api/response/popup_notification_response.dart';
import '../widgets/custom_dialog.dart';
import '../widgets/bottom_navbar.dart';
import '../widgets/popup_notification.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shimmer/shimmer.dart';
import 'package:InstiApp/main.dart' as main_app;
import 'package:InstiApp/src/utils/blogs_popup.dart';
import 'package:InstiApp/src/utils/responsive.dart';

bool blogsPopupShown = true;

class Homepage extends StatefulWidget {
  const Homepage({super.key});

  @override
  State<Homepage> createState() => _HomepageState();
}

class _HomepageState extends State<Homepage> with TickerProviderStateMixin {
  static const String _handledPopupNotificationIdsKey =
      'handledPopupNotificationIds';
  static const String _messMenuHostelKey = 'mess_menu_selected_hostel';
  static const MethodChannel _messMenuWidgetChannel =
      MethodChannel('instiapp/mess_menu_widget');
  static final InstiAppApi _messMenuLastUpdatedApi = InstiAppApi(
    Dio(BaseOptions(baseUrl: messMenuLastUpdatedApiBaseUrl)),
    baseUrl: messMenuLastUpdatedApiBaseUrl,
  );

  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  String currentpage = 'homepage';
  Constants myConstants = Constants();

  List<String> meals = ['Breakfast', 'Lunch', 'Snacks', 'Dinner'];
  List<TimeOfDay> mealEndTimes = [
    TimeOfDay(hour: 10, minute: 0), // Breakfast ends at 10:00 AM
    TimeOfDay(hour: 14, minute: 0), // Lunch ends at 2:00 PM (14:00)
    TimeOfDay(hour: 18, minute: 0), // Snacks ends at 6:00 PM (18:00)
    TimeOfDay(hour: 22, minute: 0), // Dinner ends at 10:00 PM (22:00)
  ];

  String _selectedHostel = '1';
  bool _hasAppliedHostel = false;
  String _selectedDay = 'Monday';
  String _lastUpdatedText = 'Last updated unavailable';
  int _lastUpdatedRequestId = 0;
  int selectedMeal = 0;
  bool showQR = false;
  bool firstBuild = true;
  bool error = false;
  bool loading = true;
  String qrString = "";

  // Page Controller for swipe navigation
  late PageController _pageController;
  int _currentPageIndex = 0;

  final GlobalKey _homepageContentKey = GlobalKey();
  bool _homepageCanScroll = false;

  void _updateHomepageScrollability() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final contentHeight =
          _homepageContentKey.currentContext?.size?.height ?? 0;
      final responsive =
          Responsive(context, bottomPadding: main_app.systemBottomPadding);
      final availableHeight = MediaQuery.of(context).size.height -
          responsive.h(52) -
          responsive.h(115);
      final canScroll = contentHeight > availableHeight;
      if (canScroll != _homepageCanScroll)
        setState(() => _homepageCanScroll = canScroll);
    });
  }

  // Animation controllers for navbar
  late AnimationController _navIndicatorController;
  late AnimationController _navScaleController;
  late AnimationController _qrStripeController;
  late Animation<double> _qrStripeAnimation;
  //added for fadein
  late AnimationController _fadeInController;
  late Animation<double> _fadeInAnimation;

  // Track previous index for animation direction
  bool _isRefreshingHostels = false;

  StreamSubscription<bool>? _hostelErrorSub;
  bool _offlineSnackShown = false;

  String _formatMeal(String? meal) {
    if (meal == null || meal.trim().isEmpty) {
      return 'No menu uploaded';
    }

    final formatted = meal
        .split(RegExp(r'[\n,]'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .join(' • ');

    return formatted.isEmpty ? 'No menu uploaded' : formatted;
  }

  void _setLastUpdatedText(String text, int requestId) {
    if (!mounted || requestId != _lastUpdatedRequestId) return;
    setState(() => _lastUpdatedText = text);
  }

  Future<void> _restoreMessMenuHostel(String? profileHostel) async {
    String? savedHostel;
    try {
      final preferences = await SharedPreferences.getInstance();
      savedHostel = preferences.getString(_messMenuHostelKey)?.trim();
    } catch (error) {
      debugPrint('Failed to restore the Mess Menu hostel: $error');
    }
    if (!mounted || _hasAppliedHostel) return;

    final savedSelection = savedHostel != null && savedHostel.isNotEmpty
        ? savedHostel
        : null;
    final profileSelection = profileHostel?.trim().replaceAll('H-', '');
    setState(() {
      _selectedHostel = savedSelection ??
          (profileSelection?.isNotEmpty == true ? profileSelection! : '1');
    });
    if (savedSelection != null) {
      unawaited(_syncMessMenuWidgetHostel(savedSelection));
    }
    unawaited(_loadMessMenuLastUpdated(_selectedHostel));
  }

  Future<void> _saveMessMenuHostel(String hostel) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setString(_messMenuHostelKey, hostel)) {
        debugPrint('Failed to save the Mess Menu hostel');
      }
    } catch (error) {
      debugPrint('Failed to save the Mess Menu hostel: $error');
    }
    if (_selectedHostel == hostel) {
      await _syncMessMenuWidgetHostel(hostel);
    }
  }

  Future<void> _syncMessMenuWidgetHostel(String hostel) async {
    try {
      await _messMenuWidgetChannel.invokeMethod<void>(
        'syncHostel',
        {'hostel': hostel},
      );
    } on PlatformException catch (error) {
      debugPrint('Failed to sync mess-menu widget hostel: $error');
    } on MissingPluginException catch (error) {
      debugPrint('Mess-menu widget sync is unavailable: $error');
    }
  }

  Future<void> _loadMessMenuLastUpdated(String hostel) async {
    final requestId = ++_lastUpdatedRequestId;
    setState(() => _lastUpdatedText = 'Checking last update...');

    try {
      final response = await _messMenuLastUpdatedApi.getMessMenuLastUpdated(
        messMenuLastUpdatedHostelCode(hostel),
      );
      if (!response.success) {
        throw const FormatException(
            'Last-updated endpoint returned success=false');
      }

      _setLastUpdatedText(
        'Last updated ${DateFormat('d MMM yyyy').format(response.lastUpdated)}',
        requestId,
      );
    } on DioException catch (error) {
      debugPrint('Failed to fetch mess menu last-updated date: $error');
      _setLastUpdatedText('Last updated unavailable', requestId);
    } on FormatException catch (error) {
      debugPrint('Invalid mess menu last-updated response: $error');
      _setLastUpdatedText('Last updated unavailable', requestId);
    } on ArgumentError catch (error) {
      debugPrint('Invalid hostel for mess menu last-updated request: $error');
      _setLastUpdatedText('Last updated unavailable', requestId);
    }
  }

  String _mealString(List<Hostel> hostels) {
    if (_selectedHostel.isEmpty) return 'No menu';

    try {
      // 1. pick hostel
      final hostel = hostels.firstWhere((h) => h.shortName == _selectedHostel,
          orElse: () => Hostel());

      // 2. pick day (Mon=1 … Sun=7)
      final dayEntry = HostelMess.dayToName.entries.firstWhere(
          (e) => e.value.startsWith(_selectedDay),
          orElse: () => const MapEntry(1, 'Monday'));
      final dayIndex = dayEntry.key;

      final mess = hostel.mess
          ?.firstWhere((m) => m.day == dayIndex, orElse: () => HostelMess());

      // 3. pick meal
      String? meal;
      switch (selectedMeal) {
        case 0:
          meal = mess?.breakfast;
          break;
        case 1:
          meal = mess?.lunch;
          break;
        case 2:
          meal = mess?.snacks;
          break;
        case 3:
          meal = mess?.dinner;
          break;
        default:
          meal = null;
      }

      return _formatMeal(meal);
    } catch (e) {
      return 'Menu not available';
    }
  }

  void generateQR() {
    setState(() {
      loading = true;
      error = false;
    });

    final profile = BlocProvider.of(context)!.bloc.currSession?.profile;

    if (profile != null) {
      final qr_encryption = QREncryption(profile);
      final qr = qr_encryption.Encrypt();

      setState(() {
        qrString = qr;
        loading = false;
      });
    } else {
      setState(() {
        error = true;
        loading = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();

    _fadeInController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _fadeInAnimation = CurvedAnimation(
      parent: _fadeInController,
      curve: Curves.easeIn,
    );

    // Initialize page controller
    _pageController = PageController(initialPage: _currentPageIndex);

    // Initialize animation controllers
    _navIndicatorController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _navScaleController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    // Initialize QR stripe animation controller
    _qrStripeController = AnimationController(
      duration: const Duration(milliseconds: 5000),
      vsync: this,
    )..repeat();

    // QR stripe animation: from left (-1.0) to middle (0.0)
    _qrStripeAnimation = Tween<double>(
      begin: -1.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _qrStripeController,
      curve: Curves.linear,
    ));

    // Start with indicator at first position
    _navIndicatorController.forward();

    // Set initial values
    _selectedDay = getCurrentDay();
    selectedMeal = getCurrentMealSlot();

    // Start QR stripe animation when app opens
    // WidgetsBinding.instance.addPostFrameCallback((_) {
    //   if (mounted) {
    //     _qrStripeController.forward();
    //   }
    // });
  }

  void _onPageSwiped(int index) {
    _currentPageIndex = index;

    _navIndicatorController
      ..reset()
      ..forward();

    setState(() {});
  }

  void _onNavTap(int index) {
    if (index == _currentPageIndex) return;

    _currentPageIndex = index;

    // Animate ONLY navbar
    _navIndicatorController
      ..reset()
      ..forward();

    _navScaleController
      ..reset()
      ..forward().then((_) => _navScaleController.reverse());

    // Instant page change (NO animation)
    _pageController.jumpToPage(index);

    setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (firstBuild) {
      final args =
          ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      if (args != null && args['fadeIn'] == true) {
        _fadeInController.forward();
      } else {
        _fadeInController.value = 1.0; // Skip animation, show immediately
      }
    }
    if (firstBuild) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final bloc = BlocProvider.of(context)!.bloc;

        unawaited(_restoreMessMenuHostel(bloc.currSession?.profile?.hostel));

        _hostelErrorSub = bloc.hostelNetworkError.listen((failed) {
          if (!mounted) return;

          if (failed) {
            if (!_offlineSnackShown) {
              _offlineSnackShown = true;
              _showOfflineSnackBarOnce();
            }
          } else {
            // Network recovered → allow snackbar again in future failures
            _offlineSnackShown = false;
          }
        });

        // Update hostels and generate QR
        setState(() {
          _isRefreshingHostels = true;
        });

        bloc.updateHostels().whenComplete(() {
          if (!mounted) return;

          setState(() {
            _isRefreshingHostels = false;
          });
        });

        generateQR();

        setState(() {
          firstBuild = false;
        });

        // Show active popup notifications unless the user has already
        // dismissed or acted on that notification.
        _maybeShowCalendarUpdatePopup();
      });
    }
  }

  void _showOfflineSnackBarOnce() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text('Offline — showing cached mess menu'),
          duration: Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
    });
  }

  Future<void> _maybeShowCalendarUpdatePopup() async {
    if (!mounted) return;

    final bloc = BlocProvider.of(context)!.bloc;
    List<PopupNotificationResponse> popups;
    try {
      popups = await bloc.getPopupNotifications();
    } catch (e) {
      print('Popup fetch failed: $e');
      return;
    }

    if (!mounted || popups.isEmpty) return;

    SharedPreferences preferences;
    try {
      preferences = await SharedPreferences.getInstance();
    } catch (e, st) {
      print('Failed to load handled popup notifications: $e');
      print(st);
      return;
    }
    if (!mounted) return;

    final handledPopupIds =
        preferences.getStringList(_handledPopupNotificationIdsKey)?.toSet() ??
            <String>{};
    PopupNotificationResponse? popup;
    for (final notification in popups) {
      if (notification.id == null ||
          !handledPopupIds.contains(notification.id.toString())) {
        popup = notification;
        break;
      }
    }
    if (popup == null) return;

    final selectedPopup = popup;
    final linkInfo = _parsePopupLink(selectedPopup.links);

    Future<void> persistHandled() async {
      if (selectedPopup.id == null) return;
      final preferences = await SharedPreferences.getInstance();
      final handledIds =
          preferences.getStringList(_handledPopupNotificationIdsKey) ?? [];
      final popupId = selectedPopup.id.toString();
      if (!handledIds.contains(popupId)) {
        handledIds.add(popupId);
        final saved = await preferences.setStringList(
          _handledPopupNotificationIdsKey,
          handledIds,
        );
        if (!saved) {
          throw StateError('Failed to persist handled popup notification.');
        }
      }
    }

    Future<void> markReadOnServer() async {
      if (selectedPopup.id == null) return;
      try {
        await bloc.markPopupNotificationRead(selectedPopup.id!);
      } catch (e, st) {
        print("POPUP HOMEPAGE ERROR: $e");
        print(st);
      }
    }

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (dialogContext) {
        Future<void> handlePopupAction() async {
          try {
            await persistHandled();
          } catch (e, st) {
            print('Failed to persist handled popup notification: $e');
            print(st);
          }
          if (dialogContext.mounted) {
            Navigator.of(dialogContext).pop();
          }
          unawaited(markReadOnServer());
        }

        return PopupNotification(
          heading: selectedPopup.heading ?? '',
          description: selectedPopup.shortDescription ?? '',
          imageUrl: selectedPopup.imageUrl,
          ctalabel: (linkInfo['label']?.isNotEmpty ?? false)
              ? linkInfo['label']!
              : 'Update now',
          onDismiss: handlePopupAction,
          onUpdateNow: () async {
            await handlePopupAction();
            await _launchUrl(linkInfo['url']);
          },
        );
      },
    );
  }

  Map<String, String?> _parsePopupLink(List<dynamic>? links) {
    if (links == null || links.isEmpty) return const {'url': null, 'label': null};
    final first = links.first;
    if (first is Map) {
      return {
        'url': first['url']?.toString(),
        'label': first['label']?.toString(),
      };
    }
    if (first is String) {
      return {'url': first, 'label': null};
    }
    return const {'url': null, 'label': null};
  }

  Future<void> _launchUrl(String? urlString) async {
    if (urlString == null || urlString.isEmpty) return;
    final uri = Uri.tryParse(urlString);
    if (uri == null) return;

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      // ignore, matches the existing messi-icon link handler's tolerance
    }
  }

  int getCurrentMealSlot() {
    final now = TimeOfDay.fromDateTime(DateTime.now());

    // Find the current or next meal
    for (int i = 0; i < mealEndTimes.length; i++) {
      final end = mealEndTimes[i];

      if (_isBeforeOrEqual(now, end)) {
        return i;
      }
    }

    return 0;
  }

  bool _isBeforeOrEqual(TimeOfDay a, TimeOfDay b) {
    return a.hour < b.hour || (a.hour == b.hour && a.minute <= b.minute);
  }

  String getCurrentDay() {
    final weekdayIndex = DateTime.now().weekday; // 1=Mon ... 7=Sun
    return [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ][weekdayIndex - 1];
  }

  @override
  void dispose() {
    _fadeInController.dispose(); //added for fadein
    _hostelErrorSub?.cancel();
    _pageController.dispose();
    _navIndicatorController.dispose();
    _navScaleController.dispose();
    _qrStripeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final responsive =
        Responsive(context, bottomPadding: main_app.systemBottomPadding);

    return FadeTransition(
      opacity: _fadeInAnimation,
      child: ScaffoldMessenger(
        key: _scaffoldMessengerKey,
        child: Scaffold(
          backgroundColor: Color.fromRGBO(246, 246, 246, 1),
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              // Main content with swipe navigation
              PageView(
                controller: _pageController,
                onPageChanged: (index) {
                  FocusScope.of(context).unfocus();
                  _onPageSwiped(index);
                },
                physics: const ClampingScrollPhysics(),
                children: [
                  Padding(
                    padding: EdgeInsets.only(bottom: responsive.h(90)),
                    child: Homepagewidget(),
                  ),
                  Padding(
                    padding: EdgeInsets.only(bottom: responsive.h(50)),
                    child: FeedPage(),
                  ),
                  Padding(
                    padding: EdgeInsets.only(bottom: responsive.h(0)),
                    child: ExplorePage(),
                  ),
                  // Padding(
                  //   padding: EdgeInsets.only(bottom: responsive.h(80)),
                  //   child: CommunityPage(),
                  // ),
                  Padding(
                    padding: EdgeInsets.only(bottom: responsive.h(80)),
                    child: CalendarPage(),
                  ),
                ],
              ),

              // Bottom Navigation Bar
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(
                      bottom: responsive.h(5 + main_app.systemBottomPadding)),
                  child: InstiBottomNavBar(
                    items: const [
                      NavBarItem(
                          label: 'Home',
                          iconPath: 'assets/homepage/icons/home.svg'),
                      NavBarItem(
                          label: 'Feed',
                          iconPath: 'assets/homepage/icons/loader.svg'),
                      NavBarItem(
                          label: 'Explore',
                          iconPath: 'assets/homepage/icons/search.svg'),
                      // NavBarItem(
                      //     label: 'Communities',
                      //     iconPath: 'assets/homepage/icons/message-square.svg'),
                      NavBarItem(
                          label: 'Calendar',
                          iconPath: 'assets/homepage/icons/calendar.svg'),
                    ],
                    currentIndex: _currentPageIndex,
                    onTap: _onNavTap,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> daysList =
      HostelMess.dayToName.values.map((d) => d.substring(0, 1)).toList();
  List<String> daysKeys =
      HostelMess.dayToName.values.map((d) => d.substring(0)).toList();

  void _openFilterBottomSheet(List<Hostel> hostels) {
    final responsive =
        Responsive(context, bottomPadding: main_app.systemBottomPadding);
    String tempSelectedDay = _selectedDay;
    String tempSelectedHostel = _selectedHostel;
    bool hostelSelected = false;
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (BuildContext context) {
          return StatefulBuilder(
              builder: (BuildContext context, StateSetter setModalState) {
            return FractionallySizedBox(
              heightFactor: 0.6632,
              child: Container(
                decoration: BoxDecoration(
                    color: Color(0xFFF6F6F6),
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(16))),
                // height: MediaQuery.of(context).size.height * responsive.h(0.6632),
                // height: responsive.h(0.6632),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                          horizontal: responsive.w(16),
                          vertical: responsive.h(24)),
                      child: Text(
                        "Mess Menu for...",
                        style: TextStyle(
                            fontSize: responsive.sp(20),
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                    Container(
                      width: responsive.w(412),
                      height: responsive.h(52),
                      child: Row(
                        children: [
                          Container(
                            width: responsive.w(129),
                            height: responsive.h(52),
                            color: myConstants.instiappGrey,
                            child: Stack(
                              children: [
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                      responsive.w(16),
                                      responsive.h(16),
                                      responsive.w(84),
                                      responsive.h(15)),
                                  child: Text(
                                    "Day",
                                    style: TextStyle(
                                        fontSize: responsive.sp(16),
                                        fontWeight: FontWeight.w500),
                                  ),
                                ),
                                Positioned(
                                    left: responsive.w(0),
                                    right: responsive.w(124),
                                    child: Container(
                                      width: responsive.w(4),
                                      height: responsive.h(52),
                                      decoration: BoxDecoration(
                                          color: myConstants.instiappBlue,
                                          borderRadius: BorderRadius.horizontal(
                                              right: Radius.circular(5))),
                                    ))
                              ],
                            ),
                          ),
                          Container(
                            width: responsive.w(282),
                            height: responsive.h(52),
                            color: myConstants.instiappGrey,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                  responsive.w(11),
                                  responsive.h(12),
                                  responsive.w(5),
                                  responsive.h(10)),
                              child: Row(
                                children: [
                                  for (int i = 0; i < daysList.length; i++) ...[
                                    dayContainer(daysList[i],
                                        tempSelectedDay == daysKeys[i], () {
                                      setModalState(() {
                                        tempSelectedDay = daysKeys[i];
                                      });
                                    }),
                                    SizedBox(
                                      width: responsive.w(8),
                                    )
                                  ]
                                ],
                              ),
                            ),
                          )
                        ],
                      ),
                    ),
                    SizedBox(
                      height: responsive.h(8),
                    ),
                    Container(
                      width: responsive.w(412),
                      height: responsive.h(348),
                      child: Row(
                        children: [
                          Column(
                            children: [
                              Container(
                                width: responsive.w(125),
                                height: responsive.h(52),
                                color: myConstants.instiappGrey,
                                child: Stack(
                                  children: [
                                    Padding(
                                      padding: EdgeInsets.fromLTRB(
                                          responsive.w(16),
                                          responsive.h(16),
                                          responsive.w(51),
                                          responsive.h(15)),
                                      child: Text(
                                        "Hostel",
                                        style: TextStyle(
                                            fontSize: responsive.sp(16),
                                            fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                    Positioned(
                                        left: responsive.w(0),
                                        right: responsive.w(120),
                                        child: Container(
                                          width: responsive.w(4),
                                          height: responsive.h(52),
                                          decoration: BoxDecoration(
                                              color: myConstants.instiappBlue,
                                              borderRadius:
                                                  BorderRadius.horizontal(
                                                      right:
                                                          Radius.circular(5))),
                                        ))
                                  ],
                                ),
                              ),
                              Container(
                                width: responsive.w(125),
                                height: responsive.h(296),

                                decoration: BoxDecoration(
                                    color: Color(0xFFF6F6F6),
                                    borderRadius: BorderRadius.horizontal(
                                        right: Radius.circular(16))),
                                //child: Text("data"),
                              )
                            ],
                          ),
                          Container(
                            width: responsive.w(286),
                            height: responsive.h(348),
                            padding: EdgeInsets.only(
                                top: responsive.h(16), left: responsive.w(20)),
                            color: myConstants.instiappGrey,
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ...hostels
                                      .where((h) => h.shortName != 'qip')
                                      .map((h) {
                                    final value = h.shortName!;
                                    final name = (value == 'tansa')
                                        ? value
                                        : 'Hostel ${value}';
                                    final isSelected =
                                        tempSelectedHostel == h.shortName;
                                    // return RadioListTile(
                                    //   value: value,
                                    //   groupValue: _selectedHostel,
                                    //   onChanged: (newValue){
                                    //     setModalState((){
                                    //       _selectedHostel=newValue as String;
                                    //     });
                                    //   },
                                    //   title: Text(
                                    //     name,
                                    //     style: TextStyle(
                                    //       fontWeight: FontWeight.w500
                                    //     ),
                                    //   ),
                                    //   activeColor: myConstants.instiappBlue,
                                    //   contentPadding: EdgeInsets.zero,
                                    //   dense: true,
                                    //   visualDensity: VisualDensity(vertical: -3),
                                    //   );
                                    return Column(
                                      children: [
                                        GestureDetector(
                                          onTap: () {
                                            setModalState(() {
                                              tempSelectedHostel = h.shortName!;
                                              hostelSelected = true;
                                            });
                                          },
                                          child: Row(
                                            children: [
                                              Container(
                                                  width: responsive.w(16),
                                                  height: responsive.h(16),
                                                  decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      border: Border.all(
                                                          color:
                                                              Color(0xFFD2D5DA),
                                                          width: responsive
                                                              .w(1.5))),
                                                  child: isSelected
                                                      ? Center(
                                                          child: Container(
                                                            height: responsive
                                                                .h(14),
                                                            width: responsive
                                                                .w(14),
                                                            decoration:
                                                                BoxDecoration(
                                                              shape: BoxShape
                                                                  .circle,
                                                              color: isSelected
                                                                  ? myConstants
                                                                      .instiappBlue
                                                                  : Colors
                                                                      .transparent,
                                                            ),
                                                            child: Center(
                                                              child: Container(
                                                                height:
                                                                    responsive
                                                                        .h(6),
                                                                width:
                                                                    responsive
                                                                        .w(6),
                                                                decoration:
                                                                    BoxDecoration(
                                                                  shape: BoxShape
                                                                      .circle,
                                                                  color: isSelected
                                                                      ? Colors
                                                                          .white
                                                                      : Colors
                                                                          .transparent,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        )
                                                      : null),
                                              SizedBox(
                                                width: responsive.w(12),
                                              ),
                                              Text(
                                                name,
                                                style: TextStyle(
                                                    fontWeight:
                                                        FontWeight.w500),
                                              ),
                                            ],
                                          ),
                                        ),
                                        SizedBox(
                                          height: responsive.h(16),
                                        )
                                      ],
                                    );
                                  }).toList()
                                ],
                              ),
                            ),
                          )
                        ],
                      ),
                    ),
                    SizedBox(height: responsive.h(27)),
                    Container(
                      padding: EdgeInsets.only(right: responsive.w(16)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          GestureDetector(
                            onTap: () {
                              Navigator.pop(context);
                              setState(() {
                                _selectedDay = tempSelectedDay;
                                if (hostelSelected) {
                                  _selectedHostel = tempSelectedHostel;
                                  _hasAppliedHostel = true;
                                }
                              });
                              if (hostelSelected) {
                                unawaited(
                                  _saveMessMenuHostel(tempSelectedHostel),
                                );
                                unawaited(
                                  _loadMessMenuLastUpdated(tempSelectedHostel),
                                );
                              }
                            },
                            child: Container(
                              height: responsive.h(60),
                              width: responsive.w(165),
                              decoration: BoxDecoration(
                                  image: const DecorationImage(
                                    image: AssetImage(
                                        "assets/buynsell/filterbutton.png"),
                                    fit: BoxFit.cover,
                                  ),
                                  color: myConstants.instiappDark,
                                  borderRadius: BorderRadius.circular(50)),
                              child: Center(
                                child: Text(
                                  "Apply",
                                  style: TextStyle(
                                      fontSize: responsive.sp(18),
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  ],
                ),
              ),
            );
          });
        });
  }

  void _openBlogsBottomSheet() {
    final hostContext = context;
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (BuildContext context) {
          return StatefulBuilder(
              builder: (BuildContext context, StateSetter setModalState) {
            return FractionallySizedBox(
              heightFactor: 0.52,
              child: BlogsPopup(hostContext: hostContext),
            );
          });
        });
  }

  Widget dayContainer(String day, bool isSelected, VoidCallback onTap) {
    final responsive =
        Responsive(context, bottomPadding: main_app.systemBottomPadding);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: responsive.h(30),
        width: responsive.w(30),
        padding: EdgeInsets.symmetric(
            vertical: responsive.h(3), horizontal: responsive.w(7)),
        decoration: BoxDecoration(
            color: isSelected ? myConstants.instiappBlue : Colors.white,
            borderRadius: BorderRadius.circular(8)),
        child: Center(
          child: Text(
            day,
            style: TextStyle(
                fontSize: responsive.w(18),
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.white : Colors.black),
          ),
        ),
      ),
    );
  }

  Widget services(
      String name, String path, Map<String, dynamic> services_icon) {
    final responsive =
        Responsive(context, bottomPadding: main_app.systemBottomPadding);
    return InkWell(
      onTap: () {
        if (name == "Buy & Sell") {
          Navigator.of(context).pushNamed('/buynsell');
        } else if (name == "Maps") {
          Navigator.of(context).pushNamed('/map');
        } else if (name == "Blogs") {
          // Navigator.of(context).pushNamed('/placeblog');
          _openBlogsBottomSheet();
        } else if (name == "Quick Links") {
          Navigator.of(context).pushNamed('/quicklinks');
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: responsive.h(94),
          width: responsive.w(180),
          decoration: BoxDecoration(
              color: myConstants.instiappGrey,
              borderRadius: BorderRadius.circular(12)),
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                  left: responsive.w(12),
                  top: responsive.h(12),
                  //right: 72,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        services_icon["Title"],
                        style: TextStyle(
                          color: const Color(0xFF0F1620),
                          fontSize: responsive.sp(16),
                          fontFamily: 'DM Sans',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        services_icon["Subtitle"],
                        style: TextStyle(
                            color: Colors.grey[700],
                            fontSize: responsive.sp(11),
                            fontWeight: FontWeight.w500),
                      )
                    ],
                  )),
              services_icon["Title"] == "Buy & Sell"
                  ? Positioned(
                      bottom: responsive.h(12),
                      left: responsive.w(12),
                      child: Container(
                        width: responsive.w(37),
                        height: responsive.h(16),
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            color: myConstants.instiappBlue),
                        child: Center(
                          child: Text(
                            "New!",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: responsive.sp(10),
                            ),
                          ),
                        ),
                      ))
                  : SizedBox(),
              Positioned(
                right: services_icon["Positions"][2],
                left: services_icon["Positions"][0],
                bottom: services_icon["Positions"][3],
                top: services_icon["Positions"][1],
                child: SizedBox(
                  width: responsive.w(37),
                  height: responsive.h(16),
                  child: SvgPicture.asset(
                    services_icon["Path"],
                    fit: BoxFit.fill,
                  ),
                ),
              ),
              // Positioned(
              //     left: 95,
              //     top: 12,
              //     right: 0,
              //     bottom: 0,
              //     child: ClipRRect(
              //       borderRadius: BorderRadius.circular(12),
              //       child: SvgPicture.asset(
              //         'assets/homepage/icons/star.svg',
              //       ),
              //     )),
              // Positioned(
              //     left: 122,
              //     top: 31,
              //     right: 0,
              //     bottom: 0,
              //     child: SvgPicture.asset('assets/homepage/icons/${path}.svg'))
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget customAppBar() {
    final responsive =
        Responsive(context, bottomPadding: main_app.systemBottomPadding);
    final bloc = BlocProvider.of(context)!.bloc;

    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: Color.fromRGBO(246, 246, 246, 1),
      elevation: 0,
      flexibleSpace: SafeArea(
          child: Padding(
        padding: EdgeInsets.symmetric(
            horizontal: responsive.w(16), vertical: responsive.h(0)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            StreamBuilder<Session?>(
              stream: bloc.session,
              builder: (context, snapshot) {
                final isLoggedIn =
                    snapshot.hasData && snapshot.data?.profile != null;
                final user = snapshot.data?.profile;

                Widget avatarContent;
                if (snapshot.connectionState == ConnectionState.waiting) {
                  avatarContent =
                      Center(child: CircularProgressIndicator(strokeWidth: 2));
                } else if (snapshot.hasError) {
                  avatarContent =
                      Icon(Icons.error_outline, size: 28, color: Colors.red);
                } else if (isLoggedIn) {
                  avatarContent = ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.network(
                      user!.userProfilePictureUrl ?? '',
                      width: responsive.w(44),
                      height: responsive.h(44),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        Icons.person,
                        size: responsive.sp(28),
                        color: Colors.grey,
                      ),
                    ),
                  );
                } else {
                  avatarContent = Icon(
                    Icons.person_outline,
                    size: responsive.sp(28),
                    color: Colors.red,
                  );
                }

                return InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () {
                    if (isLoggedIn) {
                      UserPage.navigateWith(context, bloc, user);
                    } else {
                      Navigator.of(context).pushReplacementNamed('/');
                    }
                  },
                  child: Container(
                    width: 78,
                    height: 40,
                    clipBehavior: Clip.antiAlias,
                    decoration: ShapeDecoration(
                      color: const Color(0xFF121D2C),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(100),
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          left: 46,
                          top: 12,
                          child: Text(
                            'ID',
                            style: TextStyle(
                              color: const Color(0xFFE2E2E2),
                              fontSize: 16,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 5,
                          top: 5,
                          child: Container(
                            width: 30,
                            height: 30,
                            clipBehavior: Clip.antiAlias,
                            decoration: ShapeDecoration(
                              shape: RoundedRectangleBorder(
                                side: BorderSide(width: 1, color: Colors.white),
                                borderRadius: BorderRadius.circular(100),
                              ),
                            ),
                            child: avatarContent,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            Container(
              margin: EdgeInsets.only(right: responsive.w(26)),
              width: responsive.h(52),
              height: responsive.h(52),
              child: Stack(
                children: [
                  Container(
                    height: responsive.h(52),
                    width: responsive.h(52),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        image: DecorationImage(
                            image: AssetImage(
                                'assets/homepage/images/instiappnew.png'),
                            fit: BoxFit.cover)),
                  )
                ],
              ),
            ),            
            Container(
              width: responsive.h(52),
              height: responsive.h(52),
              child: Stack(
                children: [
                  StreamBuilder<UnmodifiableListView<dynamic>>(
                    stream: bloc.notifications,
                    builder: (context, snapshot) {
                      final count = snapshot.data?.length ?? 0;
                      return Container(
                          height: responsive.h(52),
                          width: responsive.w(52),
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              color: myConstants.instiappGrey),
                          child: Stack(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  Navigator.of(context).push(MaterialPageRoute(
                                      builder: (context) =>
                                          NotificationsPage()));
                                },
                                child: Center(
                                  child: Container(
                                    width: responsive.h(24),
                                    height: responsive.h(24),
                                    child: SvgPicture.asset(
                                      'assets/homepage/icons/bell.svg',
                                    ),
                                  ),
                                ),
                              ),
                              if (count > 0)
                                Positioned(
                                  right: responsive.w(2),
                                  top: responsive.h(4),
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                        horizontal: responsive.w(5),
                                        vertical: responsive.h(1)),
                                    constraints: BoxConstraints(
                                      minWidth: responsive.w(18),
                                      minHeight: responsive.h(18),
                                    ),
                                    decoration: BoxDecoration(
                                      color: Color(0xFFE53935),
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black26,
                                          blurRadius: 2,
                                          offset: Offset(0, 1),
                                        ),
                                      ],
                                    ),
                                    child: Center(
                                      child: Text(
                                        count > 99 ? '99+' : '$count',
                                        style: TextStyle(
                                          color: const Color(0xFFFFFFFF),
                                          fontSize: responsive.sp(10),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ));
                    },
                  )
                ],
              ),
            ),
          ],
        ),
      )),
    );
  }

  Widget Homepagewidget() {
    final responsive =
        Responsive(context, bottomPadding: main_app.systemBottomPadding);
    var bloc = BlocProvider.of(context)!.bloc;
    _updateHomepageScrollability();
    return Scaffold(
      backgroundColor: Color.fromRGBO(246, 246, 246, 1),
      appBar: PreferredSize(
          preferredSize: Size.fromHeight(responsive.h(52)),
          child: customAppBar()),
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: _homepageCanScroll
                ? const ClampingScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: responsive.h(115)),
            //margin: EdgeInsets.only(left: 10,right: 0),
            child: Column(
              key: _homepageContentKey,
              children: [
                SizedBox(height: responsive.h(20)),
                Dash(
                  direction: Axis.horizontal,
                  length: responsive.w(368),
                  dashLength: 6,
                  dashGap: 7,
                  dashColor: Color(0xFFDADADA),
                ),
                SizedBox(height: responsive.h(20)),
                Stack(
                  children: [
                    StreamBuilder<UnmodifiableListView<Hostel>>(
                      stream: bloc.hostels,
                      builder: (context, snapshot) {
                        final hostels =
                            snapshot.data ?? UnmodifiableListView<Hostel>([]);

                        final isLoading = snapshot.connectionState ==
                                ConnectionState.waiting &&
                            hostels.isEmpty;

                        return Padding(
                          padding: EdgeInsets.only(
                              left: responsive.w(21), right: responsive.w(22)),
                          child: qrClosed(
                            hostels,
                            isLoading: isLoading,
                            isRefreshing: _isRefreshingHostels,
                          ),
                        );
                      },
                    ),
                    AnimatedSwitcher(
                      duration: Duration(milliseconds: 500),
                      switchInCurve: Curves.easeIn,
                      switchOutCurve: Curves.easeOut,
                      transitionBuilder: (child, animation) {
                        final offsetAnimation = Tween<Offset>(
                          begin: Offset(0,
                              1.0), // start completely below (like bottom sheet)
                          end: Offset(0, 0), // end at its normal position
                        ).animate(CurvedAnimation(
                          parent: animation,
                          curve: Curves.fastOutSlowIn,
                        ));

                        return ClipRect(
                          child: SlideTransition(
                            position: offsetAnimation,
                            child: child,
                          ),
                        );
                      },
                      child: showQR
                          ? Padding(
                              key: ValueKey('qrOpen'),
                              padding: EdgeInsets.only(
                                  left: responsive.w(14),
                                  right: responsive.w(13)),
                              child: qrOpen(
                                  loading: loading,
                                  error: error,
                                  qrString: qrString),
                            )
                          : SizedBox.shrink(key: ValueKey('empty')),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.only(
                      left: responsive.w(21), right: responsive.w(22)),
                  child: servicesWidget(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget servicesWidget() {
    final responsive =
        Responsive(context, bottomPadding: main_app.systemBottomPadding);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Text(
              'Services',
              style: TextStyle(
                  fontSize: responsive.sp(20),
                  fontFamily: 'DM Sans',
                  fontWeight: FontWeight.w700),
            ),
          ],
        ),
        SizedBox(height: responsive.h(16)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            services("Buy & Sell", "bns_new", {
              "Title": "Buy & Sell",
              "Path": 'assets/homepage/icons/bns_new.svg',
              "Subtitle": "Deals made easy",
              "Icon Height": responsive.h(75.67),
              "Icon Width": responsive.w(90.8),
              "Positions": [97.0, 14.5, -11.0, -7.8, -7.81]
            }),
            SizedBox(width: responsive.w(8)),
            services("Maps", "maps_new", {
              "Title": "Maps",
              "Path": 'assets/homepage/icons/maps_new.svg',
              "Subtitle": "Navigate Insti",
              "Icon Height": responsive.h(72.0),
              "Icon Width": responsive.w(76.0),
              "Positions": [97.0, 14.5, -11.0, -7.8, -7.81]
            })
          ],
        ),
        SizedBox(height: responsive.h(8)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            services("Blogs", "blogs_new", {
              "Title": "Blogs",
              "Path": 'assets/homepage/icons/blogs_new.svg',
              "Subtitle": "Updates",
              "Icon Height": responsive.h(77.54),
              "Icon Width": responsive.w(72.0),
              "Positions": [97.0, 14.5, -11.0, -7.8, -7.81]
            }),
            SizedBox(width: responsive.w(8)),
            services("Quick Links", "quick_links", {
              "Title": "Quick Links",
              "Path": 'assets/homepage/icons/quick_links.svg',
              "Subtitle": "Useful Insti Links",
              "Icon Height": responsive.h(77.7),
              "Icon Width": responsive.w(80.18),
              "Positions": [97.0, 14.5, -11.0, -7.8, -7.81]
            })
          ],
        ),
      ],
    );
  }

  Widget qrOpen({
    required bool loading,
    required bool error,
    required String qrString,
  }) {
    final responsive =
        Responsive(context, bottomPadding: main_app.systemBottomPadding);
    return Stack(
      children: [
        SizedBox(
          height: responsive.h(384),
          width: double.infinity,
          child: SvgPicture.asset(
            'assets/homepage/icons/bigborder.svg',
            width: double.infinity,
            fit: BoxFit.fill,
          ),
        ),
        // FULL WIDTH BORDER BACKGROUND
        // CONTENT OVER THE BORDER (no side margin shrink)
        Container(
          height: responsive.h(382),
          width: double.infinity,
          child: Padding(
            padding: EdgeInsets.only(
              top: responsive.h(16),
              bottom: responsive.h(16),
            ),
            child: Column(
              children: [
                // TOP BAR
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: responsive.w(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _iconButton(
                        responsive,
                        'assets/homepage/icons/refresh.svg',
                        generateQR,
                      ),
                      Text(
                        'My QR',
                        style: TextStyle(
                          color: myConstants.instiappBlue,
                          fontSize: responsive.sp(20),
                          fontFamily: 'DM Sans',
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      _iconButton(
                        responsive,
                        'assets/homepage/icons/arrow_down.svg',
                        () {
                          setState(() => showQR = false);
                        },
                      ),
                    ],
                  ),
                ),

                SizedBox(height: responsive.h(26)),

                // QR BOX
                SizedBox(
                  width: responsive.w(197),
                  height: responsive.h(197),
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : error
                          ? const Center(
                              child: Text("Please log in to view QR"))
                          : QrImageView(
                              data: qrString,
                              size: responsive.w(197),
                              // embeddedImage: const AssetImage(
                              //   'assets/buynsell/DevcomLogo.png',
                              // ),
                            ),
                ),

                SizedBox(height: responsive.h(28)),

                // FOOTER TEXT
                if (!loading && !error)
                  Text(
                    'Mess • Gym • Swimming & more...',
                    style: TextStyle(
                      color: const Color(0xFF15202D),
                      fontSize: responsive.sp(14),
                      fontFamily: 'DM Sans',
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _iconButton(
    dynamic responsive,
    String asset,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        // Add .0 to ensure these are doubles
        width: responsive.h(50.0),
        height: responsive.h(50.0),
        decoration: const BoxDecoration(
          color: Color(0xFFEBEBEB),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: SvgPicture.asset(
            asset,
            width: responsive.h(24.0),
            height: responsive.h(24.0),
          ),
        ),
      ),
    );
  }

  Widget qrClosed(
    List<Hostel> hostels, {
    bool isLoading = false,
    bool isRefreshing = false,
  }) {
    final responsive =
        Responsive(context, bottomPadding: main_app.systemBottomPadding);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Mess Menu',
              style: TextStyle(
                color: const Color(0xFF15202D),
                fontSize: responsive.sp(20),
                fontFamily: 'DM Sans',
                fontWeight: FontWeight.w700,
              ),
            ),
            GestureDetector(
              onTap: () {
                _openFilterBottomSheet(hostels);
              },
              child: Padding(
                padding: EdgeInsets.only(top: responsive.h(2)),
                child: Container(
                  // width: responsive.w(94),
                  height: responsive.h(40),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(100),
                      color: myConstants.instiappGrey,
                      border: Border.all(
                          color: Color(0xFF7E8287), width: responsive.h(1))),
                  padding: EdgeInsets.fromLTRB(responsive.w(16),
                      responsive.h(5), responsive.w(7), responsive.h(3)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "${_selectedDay.substring(0, 3)}, "
                        "${(_selectedHostel == 'tansa' || _selectedHostel == 'qip') ? _selectedHostel : 'H-${_selectedHostel}'}",
                        style: TextStyle(
                          color: Color(0xCC0F1620),
                          fontWeight: FontWeight.w500,
                          fontSize: responsive.w(13),
                        ),
                      ),
                      SizedBox(width: 7),
                      Icon(
                        Icons.keyboard_arrow_down,
                        size: responsive.w(20),
                        color: Color(0xCC0F1620),
                      ),
                    ],
                  ),
                ),
              ),
            )
            // Row(
            //   children: [
            //     Container(
            //       height: 40,
            //       width: 78.5,
            //       decoration: BoxDecoration(
            //         color: myConstants.instiappGrey,
            //         borderRadius: BorderRadius.circular(20),
            //       ),
            //       child: Center(
            //         child: DropdownButton(
            //           items: HostelMess.dayToName.values
            //                   .map((d) => DropdownMenuItem(value: d.substring(0,3), child: Text(d.substring(0,3))))
            //                   .toList(),
            //           onChanged: (String? newDay) {
            //             setState(() {
            //               _dropdownDay = newDay!;
            //             });
            //           },
            //           value: _dropdownDay,
            //           icon: Icon(Icons.keyboard_arrow_down),
            //           style: TextStyle(
            //             color: Colors.grey[800],
            //             fontWeight: FontWeight.w400,
            //           ),
            //           underline: SizedBox(),
            //         ),
            //       ),
            //     ),
            //     SizedBox(width: 8),
            //     Container(
            //       height: 40,
            //       width: 78.5,
            //       decoration: BoxDecoration(
            //         color: myConstants.instiappGrey,
            //         borderRadius: BorderRadius.circular(20),
            //       ),
            //       padding: EdgeInsets.only(left: 10),
            //       child: DropdownButton(
            //         items: hostels.map((h){
            //           final name=(h.shortName! =='tansa'||h.shortName! =='qip')
            //           ? h.shortName!
            //           : 'H-${h.shortName!}';
            //           return DropdownMenuItem(
            //             value: h.shortName!,
            //             child: Text(name)
            //             );
            //         }).toList(),
            //         onChanged: (String? newValue) {
            //           setState(() {
            //             _dropdownHostel = newValue!;
            //           });
            //         },
            //         value: _dropdownHostel,
            //         icon: Padding(
            //           padding: const EdgeInsets.only(left: 7),
            //           child: Icon(Icons.keyboard_arrow_down),
            //         ),
            //         style: TextStyle(
            //           color: Colors.grey[800],
            //           fontWeight: FontWeight.w400,
            //         ),
            //         underline: SizedBox(),

            //       ),
            //     ),
            //   ],
            // )
          ],
        ),
        SizedBox(height: responsive.h(20)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: responsive.w(110),
              height: responsive.h(184),
              child: Column(
                children: [
                  for (int i = 0; i < meals.length; i++) ...[
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          selectedMeal = i;
                        });
                      },
                      child: Container(
                        height: responsive.h(40),
                        width: responsive.w(120),
                        decoration: BoxDecoration(
                          color: selectedMeal == i
                              ? myConstants.instiappGrey
                              : myConstants.instiappGrey,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: selectedMeal == i
                                ? myConstants
                                    .instiappBlue // or any border color when selected
                                : myConstants
                                    .instiappGrey, // border color when not selected
                            width: 2, // border thickness
                          ),
                        ),
                        child: Center(
                          child: Text(
                            meals[i],
                            style: TextStyle(
                              color: selectedMeal == i
                                  ? myConstants.instiappBlue
                                  : Color(0xCC0F1620),
                              fontFamily: 'DM Sans',
                              fontWeight: selectedMeal == i
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              fontSize: responsive.sp(14),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (i != meals.length - 1)
                      SizedBox(height: responsive.h(8)),
                  ],
                ],
              ),
            ),
            SizedBox(width: responsive.w(8)),
            SizedBox(
              width: responsive.w(245),
              height: responsive.h(184),
              child: Container(
                padding: EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: myConstants.instiappBlue,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: EdgeInsets.all(16),
                      width: responsive.w(241),
                      height: responsive.h(129),
                      decoration: BoxDecoration(
                        color: myConstants.instiappWhite,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: (isLoading && hostels.isEmpty) || isRefreshing
                          ? _mealShimmer(responsive)
                          : SingleChildScrollView(
                              child: Text(
                                _mealString(hostels),
                                style: TextStyle(
                                  color: const Color(0xFF1B3252),
                                  fontSize: responsive.w(14),
                                  fontFamily: 'DM Sans',
                                  fontWeight: FontWeight.w500,
                                  height: responsive.w(1.31),
                                ),
                              ),
                            ),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(
                          vertical: responsive.h(6),
                          horizontal: responsive.w(18)),
                      decoration: BoxDecoration(
                        image: DecorationImage(
                          image: AssetImage(
                              'assets/homepage/images/doodletime.png'),
                          fit: BoxFit.cover,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _lastUpdatedText,
                            style: TextStyle(
                              color: myConstants.instiappWhite,
                              fontSize: responsive.sp(14),
                              fontFamily: 'DM Sans',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (context) => CustomDialog(
                                  title: 'Open Mess-I Dashboard?',
                                  content1:
                                      'This will redirect you to the Mess-I dashboard',
                                  content2:
                                      'where you can file rebates and check your mess stats. Click open to proceed.',
                                  imageAssetPath:
                                      'assets/homepage/images/plate.svg',
                                  options: [
                                    DialogOption(
                                      text: 'Cancel',
                                      onPressed: (ctx, setProcessing) =>
                                          Navigator.of(ctx).pop(),
                                    ),
                                    DialogOption(
                                      text: 'Open',
                                      isPrimary: true,
                                      onPressed: (ctx, setProcessing) async {
                                        Navigator.of(ctx).pop(); // close dialog

                                        const String websiteUrl =
                                            "https://instamess.gymkhana.iitb.ac.in"; // your website link
                                        final Uri uri = Uri.parse(websiteUrl);

                                        try {
                                          if (await canLaunchUrl(uri)) {
                                            await launchUrl(uri,
                                                mode: LaunchMode
                                                    .externalApplication);
                                          } else {
                                            ScaffoldMessenger.of(ctx)
                                                .showSnackBar(
                                              const SnackBar(
                                                  content: Text(
                                                      'Could not open the website')),
                                            );
                                          }
                                        } catch (e) {
                                          ScaffoldMessenger.of(ctx)
                                              .showSnackBar(
                                            const SnackBar(
                                                content: Text(
                                                    'Error opening the website')),
                                          );
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                            child: Container(
                              width: responsive.w(30),
                              height: responsive.h(30),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                                image: DecorationImage(
                                  image: AssetImage(
                                      'assets/homepage/images/messi.webp'),
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          )
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: responsive.h(20)),
        Dash(
          direction: Axis.horizontal,
          length: responsive.w(368),
          dashLength: 6,
          dashGap: 7,
          dashColor: Color(0xFFDADADA),
        ),
        SizedBox(height: responsive.h(20)),
        GestureDetector(
          onTap: () {
            setState(() {
              showQR = true;
              generateQR();
            });
          },
          child: Container(
            height: responsive.h(96),
            width: responsive.w(380),
            child: Stack(
              children: [
                // SvgPicture.asset(
                //   'assets/homepage/icons/border.svg',
                //   width: responsive.w(368),
                //   fit: BoxFit.fill,
                // ),
                Container(
                  height: responsive.h(96),
                  width: responsive.w(368),
                  // padding: EdgeInsets.fromLTRB(responsive.w(16),
                  //     responsive.h(0), responsive.w(16), responsive.h(0)),
                  decoration: ShapeDecoration(
                    color: myConstants.instiappBlue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      children: [
                        // Animated QR Stripe Background
                        AnimatedBuilder(
                          animation: _qrStripeAnimation,
                          builder: (context, child) {
                            return Positioned(
                              left:
                                  _qrStripeAnimation.value * responsive.w(368),
                              top: 0,
                              bottom: 0,
                              child: SvgPicture.asset(
                                'assets/homepage/icons/qr stripe.svg',
                                height: responsive.h(96),
                                fit: BoxFit.cover,
                              ),
                            );
                          },
                        ),
                        // Content Row
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: responsive.w(16)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  Text(
                                    'My QR',
                                    style: TextStyle(
                                      color: myConstants.instiappWhite,
                                      fontSize: responsive.sp(20),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Mess • Gym • Swimming & more...',
                                    style: TextStyle(
                                      color: myConstants.instiappWhite,
                                      fontSize: responsive.sp(14),
                                      fontFamily: 'DM Sans',
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                height: responsive.h(75),
                                width: responsive.w(75),
                                child: SvgPicture.asset(
                                    'assets/homepage/icons/qr.svg'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              ],
            ),
          ),
        ),
        SizedBox(height: responsive.h(20)),
        Dash(
          direction: Axis.horizontal,
          length: responsive.w(368),
          dashLength: 6,
          dashGap: 7,
          dashColor: Color(0xFFDADADA),
        ),
        SizedBox(height: responsive.h(20)),
      ],
    );
  }

  Widget _mealShimmer(Responsive responsive) {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(4, (_) {
          return Padding(
            padding: EdgeInsets.only(bottom: responsive.h(10)),
            child: Container(
              height: responsive.h(14),
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          );
        }),
      ),
    );
  }
}

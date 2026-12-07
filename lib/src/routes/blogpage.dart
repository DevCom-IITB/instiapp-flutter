import 'dart:async';
import 'dart:core';
import 'dart:collection';
import 'dart:math' as math;
import 'package:InstiApp/src/routes/blogslogin.dart';
import 'package:flutter/material.dart';
import 'package:InstiApp/src/api/model/post.dart';
import 'package:InstiApp/src/api/model/blog_api.dart';
import 'package:InstiApp/src/api/model/user.dart';
import 'package:InstiApp/src/bloc_provider.dart';
import 'package:InstiApp/src/blocs/blog_bloc.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:fwfh_selectable_text/fwfh_selectable_text.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:InstiApp/src/utils/responsivenew.dart';
import 'dart:convert';
import 'package:html/dom.dart' as html_dom;

const Duration kNewPostWindow = Duration(hours: 12);

bool isPostNew(Post? post) {
  final DateTime? parsed = _parsePublishedDate(post?.published);
  if (parsed == null) return false;
  return DateTime.now().difference(parsed) <= kNewPostWindow;
}

DateTime? _parsePublishedDate(String? raw) {
  if (raw == null || raw.isEmpty) return null;

  final DateTime? iso = DateTime.tryParse(raw);
  if (iso != null) return iso;

  const Map<String, int> monthMap = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };
  final RegExpMatch? match = RegExp(
    r'^\s*\w+,\s*([A-Za-z]{3})[a-z]*\s+(\d{1,2}),\s*(\d{1,2}):(\d{2}):(\d{2})\s*$',
  ).firstMatch(raw);
  if (match == null) return null;

  final int? month = monthMap[match.group(1)!.toLowerCase()];
  final int? day = int.tryParse(match.group(2)!);
  final int? hour = int.tryParse(match.group(3)!);
  final int? minute = int.tryParse(match.group(4)!);
  final int? second = int.tryParse(match.group(5)!);
  if (month == null ||
      day == null ||
      hour == null ||
      minute == null ||
      second == null) {
    return null;
  }

  final DateTime now = DateTime.now();
  DateTime candidate = DateTime(now.year, month, day, hour, minute, second);
  if (candidate.isAfter(now.add(const Duration(days: 1)))) {
    candidate = DateTime(now.year - 1, month, day, hour, minute, second);
  }
  return candidate;
}

String highlightHtml(String html, String? query) {
  final normalizedQuery = query?.trim() ?? '';
  if (html.isEmpty || normalizedQuery.length < 3) return html;

  final pattern = RegExp(RegExp.escape(normalizedQuery), caseSensitive: false);
  final fragment = html_parser.parseFragment(html);

  void walk(html_dom.Node node) {
    final children = node.nodes.toList();
    for (final html_dom.Node child in children) {
      if (child.nodeType == html_dom.Node.TEXT_NODE) {
        final text = child.text ?? '';
        if (pattern.hasMatch(text)) {
          final sb = StringBuffer();
          var last = 0;
          for (final match in pattern.allMatches(text)) {
            if (match.start > last) {
              sb.write(HtmlEscape().convert(text.substring(last, match.start)));
            }
            sb.write('<span class="hl">');
            sb.write(
                HtmlEscape().convert(text.substring(match.start, match.end)));
            sb.write('</span>');
            last = match.end;
          }
          if (last < text.length) {
            sb.write(HtmlEscape().convert(text.substring(last)));
          }
          child.replaceWith(html_parser.parseFragment(sb.toString()));
        }
      } else {
        walk(child);
      }
    }
  }

  walk(fragment);
  return fragment.outerHtml;
}

class BlogTagPill extends StatelessWidget {
  final String label;
  final Color color;
  const BlogTagPill({Key? key, required this.label, required this.color})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 1.33),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

TextSpan highlight(
  String result,
  String query,
  BuildContext context, {
  TextStyle? baseStyle,
}) {
  final TextStyle negRes = baseStyle ??
      const TextStyle(
        color: Colors.black,
        fontSize: 16,
        fontFamily: 'DM Sans',
        fontWeight: FontWeight.w700,
      );
  final TextStyle posRes = negRes.copyWith(
    color: Colors.black,
    backgroundColor: const Color.fromRGBO(0, 94, 255, 0.5),
  );
  if (result == "" || query == "") return TextSpan(text: result, style: negRes);
  result = result.replaceAll('\n', " ").replaceAll("  ", "");

  var refinedMatch = result.toLowerCase();
  var refinedsearch = query.toLowerCase();

  if (refinedsearch.isEmpty || !refinedMatch.contains(refinedsearch)) {
    return TextSpan(text: result, style: negRes);
  }

  int matchIndex = refinedMatch.indexOf(refinedsearch);
  int matchEnd = matchIndex + refinedsearch.length;

  return TextSpan(
    children: [
      if (matchIndex > 0)
        TextSpan(
          text: result.substring(0, matchIndex),
          style: negRes,
        ),
      TextSpan(
        text: result.substring(matchIndex, matchEnd),
        style: posRes,
      ),
      if (matchEnd < result.length)
        highlight(
          result.substring(matchEnd),
          query,
          context,
          baseStyle: baseStyle,
        ),
    ],
  );
}

class BlogPage extends StatefulWidget {
  final int blogState;
  final String? targetPostId;

  const BlogPage({Key? key, this.blogState = 0, this.targetPostId})
      : super(key: key);

  @override
  _BlogPageState createState() => _BlogPageState();
}

class _BlogPageState extends State<BlogPage> {
  String view = 'normal';
  TextEditingController? _searchFieldController;
  Set<String> _selectedBlogDomains = <String>{};
  Set<String> _selectedBlogCategories = <String>{};
  Set<String> _selectedBlogCompanies = <String>{};
  DateTimeRange? _selectedBlogDateRange;

  late PostType postType;
  String? selectedDepartment;
  String? currquery = "";
  Timer? _blogSearchDebounce;
  @override
  void initState() {
    super.initState();
    _searchFieldController = TextEditingController();
    postType = widget.blogState == 1 ? PostType.Training : PostType.Placement;
    setUrl();
    _placementScrollController = ScrollController()..addListener(_handleScroll);
    _trainingScrollController = ScrollController()..addListener(_handleScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (firstBuild) {
      var bloc = BlocProvider.of(context)!.bloc;
      var blogBloc = bloc.getPostsBloc(postType);

      blogBloc?.query = "";
      if (widget.targetPostId != null) {
        // Filters left on the shared bloc from an earlier visit could hide
        // the post this notification points to.
        blogBloc?.setBlogFilters(
          domains: {},
          categories: {},
          companies: {},
          fromDate: null,
          toDate: null,
        );
      }
      blogBloc?.loadBlogFilters();
      blogBloc?.refresh();
      if (widget.targetPostId != null) {
        blogBloc?.loadPostById(widget.targetPostId!);
      }

      firstBuild = false;
    }
  }

  @override
  void dispose() {
    _searchFieldController?.dispose();
    _focusNode.dispose();
    _placementScrollController?.dispose();
    _trainingScrollController?.dispose();
    _blogSearchDebounce?.cancel();
    super.dispose();
  }

  void _handleBlogSearchInput(
    String value,
    PostBloc blogBloc, {
    bool immediate = false,
  }) {
    final normalizedQuery = value.trim();
    setState(() => currquery = value);
    _blogSearchDebounce?.cancel();

    if (normalizedQuery.isEmpty) {
      blogBloc.query = '';
      if (view == 'normal') {
        blogBloc.refresh(force: true, refreshThreadList: false);
      } else {
        blogBloc.refreshThreads(force: true);
      }
      return;
    }

    if (normalizedQuery.length < 3) {
      blogBloc.query = '';
      return;
    }

    void search() {
      if (!mounted) return;
      blogBloc.query = normalizedQuery;
      if (view == 'normal') {
        blogBloc.refresh(force: true, refreshThreadList: false);
      } else {
        blogBloc.refreshThreads(
          force: true,
          searchQuery: normalizedQuery,
        );
      }
    }

    if (immediate) {
      search();
    } else {
      _blogSearchDebounce = Timer(const Duration(milliseconds: 350), search);
    }
  }

  void _refreshSearchForView(PostBloc? blogBloc, String nextView) {
    if (blogBloc == null) return;
    _blogSearchDebounce?.cancel();
    final normalizedQuery = currquery?.trim() ?? '';
    final effectiveQuery = normalizedQuery.length >= 3 ? normalizedQuery : '';
    blogBloc.query = effectiveQuery;
    if (nextView == 'normal') {
      blogBloc.refresh(force: true, refreshThreadList: false);
    } else {
      blogBloc.refreshThreads(
        force: true,
        searchQuery: effectiveQuery,
      );
    }
  }

  void setUrl() {
    postType = widget.blogState == 1 ? PostType.Training : PostType.Placement;
  }

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey();

  FocusNode _focusNode = FocusNode();
  ScrollController? _placementScrollController;
  ScrollController? _trainingScrollController;
  double isFabVisible = 0;
  IconData actionIcon = Icons.search_outlined;

  ScrollController? get _activeScrollController {
    return postType == PostType.Placement
        ? _placementScrollController
        : _trainingScrollController;
  }

  void _handleScroll() {
    final controller = _activeScrollController;
    if (!mounted || controller == null || !controller.hasClients) return;
    final visible =
        controller.position.userScrollDirection == ScrollDirection.forward &&
            controller.offset > 100;
    setState(() => isFabVisible = visible ? 1 : 0);

    if (view == 'company wise' &&
        controller.position.pixels >=
            controller.position.maxScrollExtent -
                Responsive.height(300, context)) {
      BlocProvider.of(context)?.bloc.getPostsBloc(postType)?.loadMoreThreads();
    }
  }

  bool firstBuild = true;
  String? loadingReaction;
  bool _hasScrolledToTarget = false;
  int _targetScrollAttempts = 0;
  final Map<String, GlobalKey> _postKeys = {};

  int _activeBlogFilterCount() {
    return _selectedBlogDomains.length +
        _selectedBlogCategories.length +
        _selectedBlogCompanies.length +
        (_selectedBlogDateRange == null ? 0 : 1);
  }

  void _openBlogFiltersSheet() {
    final blogBloc = BlocProvider.of(context)?.bloc.getPostsBloc(postType);
    if (blogBloc == null) return;
    blogBloc.loadBlogFilters();

    final tempDomains = <String>{..._selectedBlogDomains};
    final tempCategories = <String>{..._selectedBlogCategories};
    final tempCompanies = <String>{..._selectedBlogCompanies};
    var tempDateRange = _selectedBlogDateRange;
    var activeTab = 'Domains';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StreamBuilder<bool>(
          stream: blogBloc.blogFiltersLoading,
          builder: (context, loadingSnapshot) {
            return StreamBuilder<String?>(
              stream: blogBloc.blogFiltersError,
              builder: (context, errorSnapshot) {
                return StreamBuilder<BlogFiltersResponse?>(
                  stream: blogBloc.blogFilterOptions,
                  builder: (context, optionsSnapshot) {
                    final filters = optionsSnapshot.data;
                    final tabs = <String>[
                      'Domains',
                      'Companies',
                      if (filters?.categories.isNotEmpty ?? false) 'Categories',
                      'Dates',
                    ];
                    return StatefulBuilder(
                      builder: (context, setSheetState) {
                        final selectedOptions = <String, Set<String>>{
                              'Domains': tempDomains,
                              'Companies': tempCompanies,
                              'Categories': tempCategories,
                            }[activeTab] ??
                            <String>{};
                        final options =
                            <String, List<MapEntry<String, String>>>{
                                  'Domains': (filters?.domains ?? <String>[])
                                      .map((value) => MapEntry(value, value))
                                      .toList(),
                                  'Companies': (filters?.companies ??
                                          <BlogCompanyOption>[])
                                      .map((company) => MapEntry(
                                          company.companySlug,
                                          company.companyName))
                                      .toList(),
                                  'Categories':
                                      (filters?.categories ?? <String>[])
                                          .map((value) =>
                                              MapEntry(value, value))
                                          .toList(),
                                }[activeTab] ??
                                <MapEntry<String, String>>[];

                        return FractionallySizedBox(
                          heightFactor: 0.72,
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Color(0xFFF6F6F6),
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(16),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: Responsive.width(16, context),
                                    vertical: Responsive.height(24, context),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Filter By',
                                        style: TextStyle(
                                          fontSize:
                                              Responsive.text(20, context),
                                          fontWeight: FontWeight.w700,
                                          fontFamily: 'DM Sans',
                                          color: const Color(0xFF282828),
                                        ),
                                      ),
                                      Text(
                                        '${tempDomains.length + tempCategories.length + tempCompanies.length + (tempDateRange == null ? 0 : 1)} active',
                                        style: TextStyle(
                                          fontSize:
                                              Responsive.text(14, context),
                                          fontWeight: FontWeight.w500,
                                          fontFamily: 'DM Sans',
                                          color: const Color(0xFF7E8287),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: Responsive.width(125, context),
                                        child: Column(
                                          children: [
                                            for (final tab in tabs)
                                              _buildBlogSidebarTab(
                                                label: tab,
                                                isActive: activeTab == tab,
                                                onTap: () => setSheetState(
                                                    () => activeTab = tab),
                                                context: context,
                                              ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Container(
                                          decoration: const BoxDecoration(
                                            borderRadius: BorderRadius.only(
                                              bottomLeft: Radius.circular(16),
                                            ),
                                            color: Color(0xFFEFEFEF),
                                          ),
                                          child: loadingSnapshot.data == true
                                              ? const Center(
                                                  child:
                                                      CircularProgressIndicator())
                                              : errorSnapshot.data != null
                                                  ? Center(
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .all(16),
                                                        child: Column(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Text(
                                                              'Could not load filter options: ${errorSnapshot.data}',
                                                              textAlign:
                                                                  TextAlign
                                                                      .center,
                                                            ),
                                                            TextButton(
                                                              onPressed: () => blogBloc
                                                                  .loadBlogFilters(
                                                                      force:
                                                                          true),
                                                              child: const Text(
                                                                  'Retry'),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    )
                                                  : filters == null
                                                      ? const Center(
                                                          child:
                                                              CircularProgressIndicator())
                                                      : activeTab == 'Dates'
                                                          ? _buildDateFilterContent(
                                                              tempDateRange,
                                                              sheetContext,
                                                              (range) =>
                                                                  setSheetState(
                                                                () =>
                                                                    tempDateRange =
                                                                        range,
                                                              ),
                                                            )
                                                          : options.isEmpty
                                                              ? const Center(
                                                                  child: Text(
                                                                      'No options available'))
                                                              : ListView
                                                                  .builder(
                                                                  padding:
                                                                      EdgeInsets
                                                                          .only(
                                                                    top: Responsive
                                                                        .height(
                                                                            16,
                                                                            context),
                                                                    left: Responsive
                                                                        .width(
                                                                            20,
                                                                            context),
                                                                    right: Responsive
                                                                        .width(
                                                                            12,
                                                                            context),
                                                                    bottom: Responsive
                                                                        .height(
                                                                            16,
                                                                            context),
                                                                  ),
                                                                  itemCount:
                                                                      options
                                                                          .length,
                                                                  itemBuilder:
                                                                      (context,
                                                                          index) {
                                                                    final option =
                                                                        options[
                                                                            index];
                                                                    return _buildBlogFilterOption(
                                                                      option
                                                                          .value,
                                                                      selectedOptions
                                                                          .contains(
                                                                              option.key),
                                                                      () =>
                                                                          setSheetState(
                                                                        () {
                                                                          if (!selectedOptions
                                                                              .add(option.key)) {
                                                                            selectedOptions.remove(option.key);
                                                                          }
                                                                        },
                                                                      ),
                                                                    );
                                                                  },
                                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  color: const Color(0xFFF6F6F6),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: Responsive.width(16, context),
                                    vertical: Responsive.height(16, context),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: TextButton(
                                          onPressed: () => setSheetState(() {
                                            tempDomains.clear();
                                            tempCategories.clear();
                                            tempCompanies.clear();
                                            tempDateRange = null;
                                          }),
                                          child: Text(
                                            'Clear All',
                                            style: TextStyle(
                                              color: const Color(0xFF0F1620),
                                              fontSize:
                                                  Responsive.text(18, context),
                                              fontFamily: 'DM Sans',
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                          width: Responsive.width(12, context)),
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () {
                                            final fromDate =
                                                _formatBlogFilterDate(
                                                    tempDateRange?.start);
                                            final toDate =
                                                _formatBlogFilterDate(
                                                    tempDateRange?.end);
                                            blogBloc.setBlogFilters(
                                              domains: tempDomains,
                                              categories: tempCategories,
                                              companies: tempCompanies,
                                              fromDate: fromDate,
                                              toDate: toDate,
                                            );
                                            setState(() {
                                              _selectedBlogDomains =
                                                  Set<String>.of(tempDomains);
                                              _selectedBlogCategories =
                                                  Set<String>.of(
                                                      tempCategories);
                                              _selectedBlogCompanies =
                                                  Set<String>.of(tempCompanies);
                                              _selectedBlogDateRange =
                                                  tempDateRange;
                                            });
                                            if (view == 'normal') {
                                              blogBloc.refresh(
                                                force: true,
                                                refreshThreadList: false,
                                              );
                                            } else {
                                              final query =
                                                  currquery?.trim() ?? '';
                                              blogBloc.refreshThreads(
                                                force: true,
                                                searchQuery: query.length >= 3
                                                    ? query
                                                    : '',
                                              );
                                            }
                                            Navigator.of(sheetContext).pop();
                                          },
                                          child: Container(
                                            height:
                                                Responsive.height(60, context),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF0F1620),
                                              borderRadius:
                                                  BorderRadius.circular(50),
                                              image: const DecorationImage(
                                                image: AssetImage(
                                                    'assets/blogs/reachapply.png'),
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                            alignment: Alignment.center,
                                            child: Text(
                                              'Apply',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: Responsive.text(
                                                    18, context),
                                                fontFamily: 'DM Sans',
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                    height: MediaQuery.of(sheetContext)
                                        .viewInsets
                                        .bottom),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildBlogFilterOption(
    String label,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.only(bottom: Responsive.height(12, context)),
        child: Row(
          children: [
            Container(
              width: Responsive.width(18, context),
              height: Responsive.height(18, context),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF306FDC)
                      : const Color(0xFFD2D5DA),
                  width: 1.5,
                ),
                color:
                    isSelected ? const Color(0xFF306FDC) : Colors.transparent,
              ),
              child: isSelected
                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                  : null,
            ),
            SizedBox(width: Responsive.width(12, context)),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: const Color(0xFF0F1620),
                  fontSize: Responsive.text(14, context),
                  fontFamily: 'DM Sans',
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateFilterContent(
    DateTimeRange? dateRange,
    BuildContext sheetContext,
    ValueChanged<DateTimeRange?> onChanged,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              dateRange == null
                  ? 'Filter by first post date'
                  : '${_formatBlogFilterDate(dateRange.start)} – '
                      '${_formatBlogFilterDate(dateRange.end)}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF0F1620),
                fontFamily: 'DM Sans',
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () async {
                final selectedRange = await showDateRangePicker(
                  context: sheetContext,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                  initialDateRange: dateRange,
                );
                if (selectedRange != null) onChanged(selectedRange);
              },
              icon: const Icon(Icons.date_range),
              label: Text(dateRange == null ? 'Choose dates' : 'Change dates'),
            ),
            if (dateRange != null)
              TextButton(
                onPressed: () => onChanged(null),
                child: const Text('Remove date filter'),
              ),
          ],
        ),
      ),
    );
  }

  String? _formatBlogFilterDate(DateTime? date) {
    if (date == null) return null;
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  Widget _buildBlogSidebarTab({
    required String label,
    required bool isActive,
    required VoidCallback onTap,
    required BuildContext context,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: Responsive.width(125, context),
        height: Responsive.height(52, context),
        color: const Color(0xFFEFEFEF),
        child: Stack(
          children: [
            if (isActive)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: Container(
                  width: Responsive.width(4, context),
                  decoration: const BoxDecoration(
                    color: Color(0xFF306FDC),
                    borderRadius: BorderRadius.horizontal(
                      right: Radius.circular(5),
                    ),
                  ),
                ),
              ),
            if (isActive)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: Container(
                  width: Responsive.width(104, context),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(0.0, 0.53),
                      end: Alignment(0.90, 0.53),
                      colors: [Color(0x33306FDC), Color(0x33EFEFEF)],
                    ),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.only(
                left: Responsive.width(16, context),
                top: Responsive.height(16, context),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: const Color(0xFF0F1620),
                  fontSize: Responsive.text(16, context),
                  fontFamily: 'DM Sans',
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Post>? threads;
  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Color.fromRGBO(246, 246, 246, 1),
    ));
    var bloc = BlocProvider.of(context)!.bloc;
    bool isLoggedIn = bloc.currSession != null;
    var blogBloc = bloc.getPostsBloc(postType);
    return GestureDetector(
      onTap: () {
        _focusNode.unfocus();
      },
      child: Scaffold(
          resizeToAvoidBottomInset: true,
          key: _scaffoldKey,
          body: StreamBuilder(
            stream: bloc.session,
            builder: (BuildContext context, AsyncSnapshot<Session?> snapshot) {
              if ((snapshot.hasData && snapshot.data != null) && isLoggedIn) {
                return Scaffold(
                  floatingActionButton: AnimatedOpacity(
                    opacity: isFabVisible,
                    duration: Duration(milliseconds: 200),
                    child: IgnorePointer(
                      ignoring: isFabVisible == 0,
                      child: FloatingActionButton(
                        backgroundColor: Color.fromRGBO(48, 111, 220, 1),
                        onPressed: () {
                          _activeScrollController?.animateTo(
                            0.0,
                            duration: Duration(milliseconds: 400),
                            curve: Curves.easeOut,
                          );
                        },
                        child: Icon(Icons.arrow_upward),
                      ),
                    ),
                  ),
                  backgroundColor: const Color.fromRGBO(246, 246, 246, 1),
                  body: SafeArea(
                    child: Column(
                      children: <Widget>[
                        Container(
                          height: Responsive.height(52.0, context),
                          width: MediaQuery.of(context).size.width,
                          child: Row(
                            children: [
                              Padding(
                                padding: EdgeInsets.only(
                                  left: Responsive.width(16.0, context),
                                ),
                                child: Container(
                                    height: Responsive.height(52.0, context),
                                    width: Responsive.width(52.0, context),
                                    decoration: BoxDecoration(
                                      color: const Color.fromRGBO(
                                          235, 235, 235, 0.8),
                                      borderRadius: BorderRadius.circular(26),
                                    ),
                                    child: IconButton(
                                      icon: SvgPicture.asset(
                                        'assets/blogs/arrow-left.svg',
                                        height:
                                            Responsive.height(24.0, context),
                                        width: Responsive.width(24.0, context),
                                        fit: BoxFit.none,
                                      ),
                                      onPressed: () {
                                        Navigator.of(context)
                                            .pushNamedAndRemoveUntil(
                                          '/feed',
                                          (route) => false,
                                        );
                                      },
                                    )),
                              ),
                              Expanded(
                                child: Center(
                                  child: Text(
                                    postType == PostType.Placement
                                        ? 'Placement'
                                        : 'Internship',
                                    style: TextStyle(
                                      fontSize: Responsive.text(24.0, context),
                                      fontWeight: FontWeight.w700,
                                      color: Colors.black,
                                      fontFamily: "DM Sans",
                                      fontStyle: FontStyle.normal,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: Responsive.width(52.0, context)),
                            ],
                          ),
                        ),
                        SizedBox(height: Responsive.height(4.0, context)),
                        Container(
                          margin: const EdgeInsets.only(
                              left: 16, right: 16, top: 16),
                          height: Responsive.height(53.0, context),
                          padding: EdgeInsets.only(
                              left: Responsive.width(14.0, context),
                              right: Responsive.width(14.0, context),
                              top: Responsive.height(13.0, context),
                              bottom: Responsive.height(13.0, context)),
                          decoration: BoxDecoration(
                            image: const DecorationImage(
                              image: AssetImage('assets/blogs/searchbar.png'),
                              fit: BoxFit.fill,
                            ),
                            borderRadius: BorderRadius.circular(
                                Responsive.height(2.0, context)),
                          ),
                          child: Row(
                            children: [
                              Image(
                                image: AssetImage('assets/blogs/search.png'),
                                height: Responsive.height(24.0, context),
                                width: Responsive.width(24.0, context),
                              ),
                              SizedBox(width: Responsive.width(8.0, context)),
                              Expanded(
                                child: TextField(
                                  controller: _searchFieldController,
                                  focusNode: _focusNode,
                                  style: TextStyle(
                                    fontSize: Responsive.text(16.0, context),
                                    color: Color.fromRGBO(0, 0, 0, 0.8),
                                    fontFamily: 'DM Sans',
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Search blogs',
                                    hintStyle: TextStyle(
                                      fontSize: Responsive.text(16.0, context),
                                      color: Color.fromRGBO(0, 0, 0, 0.4),
                                      fontFamily: 'DM Sans',
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                  onChanged: (query) {
                                    if (blogBloc != null) {
                                      _handleBlogSearchInput(query, blogBloc);
                                    }
                                  },
                                  onSubmitted: (query) {
                                    if (blogBloc != null) {
                                      _handleBlogSearchInput(
                                        query,
                                        blogBloc,
                                        immediate: true,
                                      );
                                    }
                                  },
                                  maxLines: 1,
                                ),
                              ),
                              SizedBox(width: Responsive.width(8.0, context)),
                              if (currquery != null && currquery!.isNotEmpty)
                                InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () {
                                    _searchFieldController?.clear();
                                    _focusNode.unfocus();
                                    if (blogBloc != null) {
                                      _handleBlogSearchInput('', blogBloc);
                                    }
                                  },
                                  child: Padding(
                                    padding: EdgeInsets.all(
                                        Responsive.width(3, context)),
                                    child: SvgPicture.asset(
                                        'assets/explore/x.svg',
                                        width: Responsive.width(24.0, context),
                                        height:
                                            Responsive.height(24.0, context)),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(height: Responsive.height(16.0, context)),
                        Container(
                            margin: EdgeInsets.only(
                                left: Responsive.width(16.0, context),
                                right: Responsive.width(16.0, context)),
                            child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  InkWell(
                                      borderRadius: BorderRadius.circular(
                                          Responsive.height(50.0, context)),
                                      onTap: _openBlogFiltersSheet,
                                      child: Container(
                                          decoration: BoxDecoration(
                                            color: const Color.fromARGB(
                                                255, 239, 239, 239),
                                            borderRadius: BorderRadius.circular(
                                                Responsive.height(
                                                    50.0, context)),
                                            border: Border.all(
                                              color: Color.fromRGBO(
                                                  210, 213, 218, 1),
                                              width: Responsive.height(
                                                  1.0, context),
                                            ),
                                          ),
                                          padding: EdgeInsets.only(
                                              left: Responsive.width(
                                                  16.0, context),
                                              right: Responsive.width(
                                                  16.0, context),
                                              top: Responsive.height(
                                                  8.0, context),
                                              bottom: Responsive.height(
                                                  8.0, context)),
                                          child: Row(
                                            children: [
                                              SvgPicture.asset(
                                                  'assets/blogs/box.svg'),
                                              SizedBox(
                                                  width: Responsive.width(
                                                      8.0, context)),
                                              Text(
                                                'Filters',
                                                style: TextStyle(
                                                  fontSize: Responsive.text(
                                                      14.0, context),
                                                  fontWeight: FontWeight.w500,
                                                  color: Colors.black,
                                                  fontFamily: "DM Sans",
                                                  fontStyle: FontStyle.normal,
                                                ),
                                              ),
                                              if (_activeBlogFilterCount() >
                                                  0) ...[
                                                SizedBox(
                                                    width: Responsive.width(
                                                        8.0, context)),
                                                Container(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal:
                                                        Responsive.width(
                                                            8.0, context),
                                                    vertical: Responsive.height(
                                                        2.0, context),
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFF306FDC),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999),
                                                  ),
                                                  child: Text(
                                                    _activeBlogFilterCount()
                                                        .toString(),
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: Responsive.text(
                                                          12.0, context),
                                                      fontFamily: 'DM Sans',
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              SizedBox(
                                                  width: Responsive.width(
                                                      8.0, context)),
                                              SvgPicture.asset(
                                                  'assets/blogs/chevron-right.svg'),
                                            ],
                                          ))),
                                  Container(
                                      child: Row(
                                    children: [
                                      Container(
                                        height:
                                            Responsive.height(36.0, context),
                                        width: Responsive.width(36.0, context),
                                        decoration: BoxDecoration(
                                          color: view == 'normal'
                                              ? const Color.fromRGBO(
                                                  48, 111, 220, 1)
                                              : const Color.fromRGBO(
                                                  239, 239, 239, 1),
                                          borderRadius: BorderRadius.circular(
                                              Responsive.height(18.0, context)),
                                        ),
                                        child: IconButton(
                                            icon: SvgPicture.asset(
                                              'assets/blogs/list2.svg',
                                              color: view == 'normal'
                                                  ? Colors.white
                                                  : Colors.black,
                                              fit: BoxFit.none,
                                            ),
                                            onPressed: () {
                                              setState(() {
                                                view = 'normal';
                                              });
                                              _refreshSearchForView(
                                                blogBloc,
                                                'normal',
                                              );
                                            }),
                                      ),
                                      SizedBox(
                                          width:
                                              Responsive.width(8.0, context)),
                                      Container(
                                        height:
                                            Responsive.height(36.0, context),
                                        width: Responsive.width(36.0, context),
                                        decoration: BoxDecoration(
                                          color: view == 'company wise'
                                              ? const Color.fromRGBO(
                                                  48, 111, 220, 1)
                                              : const Color.fromRGBO(
                                                  239, 239, 239, 1),
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: Color.fromRGBO(
                                                210, 213, 218, 1),
                                            width:
                                                Responsive.width(1.0, context),
                                          ),
                                        ),
                                        child: IconButton(
                                            icon: SvgPicture.asset(
                                              'assets/blogs/list_comp_dark.svg',
                                              color: view == 'company wise'
                                                  ? Colors.white
                                                  : Colors.black,
                                              fit: BoxFit.none,
                                            ),
                                            onPressed: () {
                                              setState(() {
                                                view = 'company wise';
                                              });
                                              _refreshSearchForView(
                                                blogBloc,
                                                'company wise',
                                              );
                                            }),
                                      ),
                                    ],
                                  ))
                                ])),
                        SizedBox(height: Responsive.height(24.0, context)),
                        Expanded(
                          child: _buildTabContent(postType, context, blogBloc),
                        )
                      ],
                    ),
                  ),
                );
              } else {
                return BlogsLogin();
              }
            },
          )),
    );
  }

  Widget _buildTabContent(
      PostType tabPostType, BuildContext context, blogBloc) {
    var bloc = BlocProvider.of(context)!.bloc;
    var tabBlogBloc = bloc.getPostsBloc(tabPostType);
    final searchQuery = currquery?.trim() ?? '';

    if (searchQuery.isNotEmpty && searchQuery.length < 3) {
      return Center(
        child: Text(
          'Enter at least 3 characters to search',
          style: TextStyle(
            fontSize: Responsive.text(14.0, context),
            fontFamily: 'DM Sans',
            color: Colors.black54,
          ),
        ),
      );
    }

    if (view == 'normal') {
      return StreamBuilder<UnmodifiableListView<Post>>(
        stream: tabBlogBloc!.blog,
        builder: (BuildContext context,
            AsyncSnapshot<UnmodifiableListView<Post>> snapshot) {
          final posts = snapshot.data;
          _scrollToTarget(posts);
          final int baseCount = (posts == null || posts.isEmpty)
              ? 0
              : ((posts.isNotEmpty && posts.last.content == null)
                  ? posts.length - 1
                  : posts.length);
          final int totalItemCount = baseCount + 1;

          return RefreshIndicator(
            onRefresh: () => tabBlogBloc.refresh(
              force: true,
              refreshThreadList: false,
            ),
            child: ListView.builder(
              controller: tabPostType == PostType.Placement
                  ? _placementScrollController
                  : _trainingScrollController,
              itemBuilder: (BuildContext context, int index) {
                return _buildPost(tabBlogBloc, index, snapshot.data, context);
              },
              itemCount: totalItemCount,
            ),
          );
        },
      );
    } else {
      return StreamBuilder<bool>(
        stream: tabBlogBloc!.threadsLoading,
        builder: (context, loadingSnapshot) {
          final isLoading = loadingSnapshot.data ?? false;
          return StreamBuilder<String?>(
            stream: tabBlogBloc.threadError,
            builder: (context, errorSnapshot) {
              final error = errorSnapshot.data;
              return StreamBuilder<UnmodifiableListView<BlogThread>>(
                stream: tabBlogBloc.threads,
                builder: (BuildContext context,
                    AsyncSnapshot<UnmodifiableListView<BlogThread>> snapshot) {
                  final threads = snapshot.data?.toList() ?? <BlogThread>[];
                  final emptyMessage = isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : error != null
                          ? Center(
                              child: Text('Could not load threads: $error'))
                          : searchQuery.length >= 3
                              ? const Center(
                                  child: Text('No matching threads found'))
                              : const SizedBox.shrink();
                  return NotificationListener<ScrollMetricsNotification>(
                    onNotification: (notification) {
                      if (notification.metrics.extentAfter <=
                          Responsive.height(300, context)) {
                        tabBlogBloc.loadMoreThreads();
                      }
                      return false;
                    },
                    child: RefreshIndicator(
                      onRefresh: () => tabBlogBloc.refreshThreads(
                        force: true,
                        searchQuery: searchQuery.length >= 3 ? searchQuery : '',
                      ),
                      child: ListView(
                        controller: tabPostType == PostType.Placement
                            ? _placementScrollController
                            : _trainingScrollController,
                        padding: EdgeInsets.only(
                          bottom: Responsive.height(16, context),
                        ),
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          if (threads.isEmpty) ...[
                            SizedBox(height: Responsive.height(220, context)),
                            emptyMessage,
                          ],
                          if (threads.isNotEmpty && error != null)
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child:
                                  Text('Could not load more threads: $error'),
                            ),
                          if (threads.isNotEmpty && isLoading)
                            const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(
                                child: CircularProgressIndicator(),
                              ),
                            ),
                          for (final thread in threads)
                            Blogthread(
                              thread.posts,
                              thread.companyName,
                              searchQuery: searchQuery,
                              key: ValueKey(
                                '${thread.id}-${thread.latestPostDate}-$searchQuery',
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      );
    }
  }

  Widget _buildPost(
      PostBloc bloc, int index, List<Post>? posts, BuildContext context) {
    bloc.inPostIndex.add(index);

    final Post? post =
        (posts != null && posts.length > index) ? posts[index] : null;

    if (post == null) {
      return Padding(
        padding: const EdgeInsets.all(8.0),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (post.content == null) {
      return Container(
          child: Padding(
        padding: EdgeInsets.symmetric(
            vertical: Responsive.height(4.0, context),
            horizontal: Responsive.width(4.0, context)),
        child: Center(
          child: Text("End of Results",
              style: TextStyle(
                fontSize: Responsive.text(16.0, context),
                fontFamily: 'DM Sans',
                fontWeight: FontWeight.w500,
                color: Colors.black,
              )),
        ),
      ));
    }
    return _post(post, bloc, context);
  }

  Widget _post(dynamic post, PostBloc bloc, BuildContext context) {
    return Container(
      key: _postKeys.putIfAbsent(post.id ?? post.guid ?? '', () => GlobalKey()),
      child: Container(
        margin: EdgeInsets.only(
            left: Responsive.width(16.0, context),
            right: Responsive.width(16.0, context),
            bottom: Responsive.height(16.0, context)),
        decoration: BoxDecoration(
          color: const Color.fromRGBO(48, 111, 220, 1),
          borderRadius: BorderRadius.circular(Responsive.height(14.0, context)),
        ),
        child: ClipRRect(
            borderRadius:
                BorderRadius.circular(Responsive.height(14.0, context)),
            child: Container(
                width: double.infinity,
                padding: EdgeInsets.only(
                    left: Responsive.width(18.0, context),
                    right: Responsive.width(16.0, context),
                    top: Responsive.height(16.0, context),
                    bottom: Responsive.height(16.0, context)),
                margin: EdgeInsets.only(left: Responsive.width(6.0, context)),
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(239, 239, 239, 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Material(
                      color: const Color.fromRGBO(239, 239, 239, 1),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                            Responsive.height(2.0, context)),
                        onTap: () async {
                          if (await canLaunchUrl(Uri.parse(post.link))) {
                            await launchUrl(
                              Uri.parse(post.link),
                              mode: LaunchMode.externalApplication,
                            );
                          }
                        },
                        child: Row(
                          children: [
                            Container(
                              height: Responsive.height(48.0, context),
                              width: Responsive.width(48.0, context),
                              decoration: BoxDecoration(
                                color: const Color.fromRGBO(48, 111, 220, 1),
                                borderRadius: BorderRadius.circular(
                                    Responsive.height(24.0, context)),
                              ),
                              child: SvgPicture.asset(
                                'assets/blogs/briefcase.svg',
                                height: Responsive.height(24.0, context),
                                width: Responsive.width(24.0, context),
                                fit: BoxFit.none,
                              ),
                            ),
                            const SizedBox(
                              width: 8,
                            ),
                            Expanded(
                              child: Container(
                                margin: EdgeInsets.only(
                                    top: Responsive.height(3.0, context),
                                    bottom: Responsive.height(3.0, context),
                                    right: Responsive.width(16.0, context)),
                                child: Container(
                                  child: RichText(
                                    text: highlight(
                                        post.title, bloc.query, context),
                                    strutStyle: StrutStyle.fromTextStyle(
                                      TextStyle(
                                        fontSize:
                                            Responsive.text(14.0, context),
                                        fontFamily: 'DM Sans',
                                        fontWeight: FontWeight.w700,
                                      ),
                                      height: Responsive.height(1.0, context),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: Responsive.width(40.0, context),
                              height: Responsive.height(48.0, context),
                              child: Material(
                                color: Colors.transparent,
                                child: Center(
                                  child: SvgPicture.asset(
                                    'assets/blogs/external-link.svg',
                                    height: Responsive.height(24.0, context),
                                    width: Responsive.width(24.0, context),
                                    fit: BoxFit.none,
                                  ),
                                ),
                              ),
                            )
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      height: Responsive.height(20.0, context),
                    ),
                    Container(
                        child: Text(
                      post.published,
                      style: TextStyle(
                        fontSize: Responsive.text(16.0, context),
                        fontFamily: 'DM Sans',
                        fontWeight: FontWeight.w700,
                        color: const Color.fromRGBO(48, 111, 220, 1),
                      ),
                    )),
                    SizedBox(
                      height: Responsive.height(8.0, context),
                    ),
                    Container(
                      child: CommonHtml(
                        data: wrapTableWithDiv(
                            highlightHtml(post.content ?? "", bloc.query)),
                        defaultTextStyle:
                            Theme.of(context).textTheme.bodyMedium ??
                                TextStyle(),
                      ),
                    ),
                  ],
                ))),
      ),
    );
  }

  void _scrollToTarget(List<Post>? posts) {
    final targetPostId = widget.targetPostId;
    if (_hasScrolledToTarget || targetPostId == null || posts == null) {
      return;
    }

    final targetIndex =
        posts.indexWhere((post) => post.id?.toString() == targetPostId);
    if (targetIndex < 0) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _hasScrolledToTarget) return;
      final targetKey = _postKeys[targetPostId];
      final targetContext = targetKey?.currentContext;

      if (targetContext != null) {
        _hasScrolledToTarget = true;
        Scrollable.ensureVisible(
          targetContext,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
          alignment: 0.1,
        );
        return;
      }

      final controller = _activeScrollController;
      if (controller == null || !controller.hasClients) return;

      _targetScrollAttempts++;
      if (_targetScrollAttempts > 20) return;

      final maxScrollExtent = controller.position.maxScrollExtent;
      final targetOffset = posts.length <= 1
          ? 0.0
          : maxScrollExtent * targetIndex / (posts.length - 1);
      controller.jumpTo(
        targetOffset.clamp(0.0, maxScrollExtent),
      );

      Future<void>.delayed(const Duration(milliseconds: 100), () {
        if (mounted && !_hasScrolledToTarget) {
          _scrollToTarget(posts);
        }
      });
    });
  }
}

String wrapTableWithDiv(String html) {
  return html.replaceAllMapped(
    RegExp(r'(<table[\s\S]*?>[\s\S]*?<\/table>)',
        multiLine: true, caseSensitive: false),
    (match) => '<div class="table-radius">${match.group(0)}</div>',
  );
}

class CommonHtml extends StatelessWidget {
  final String? data;
  final TextStyle defaultTextStyle;

  CommonHtml({this.data, required this.defaultTextStyle});

  @override
  Widget build(BuildContext context) {
    return data != null
        ? HtmlWidget(
            data ?? "",
            customStylesBuilder: (element) {
              if (element.classes.contains('hl')) {
                return {
                  'background-color': '#ffd54f',
                  'padding': '0px',
                  'border-radius': '2px',
                };
              }
              if (element.classes.contains('table-radius')) {
                return {
                  'border-radius': '8px',
                  'overflow': 'hidden',
                };
              }
              if (element.localName == 'table') {
                return {
                  'background-color': '#f6f6f6',
                  'padding': '16px',
                };
              }
              return null;
            },
            factoryBuilder: () => SelectableWidgetFactory(),
            onTapUrl: (link) async {
              if (await canLaunchUrl(Uri.parse(link))) {
                await launchUrl(
                  Uri.parse(link),
                  mode: LaunchMode.externalApplication,
                );
                return true;
              } else {
                throw "Couldn't launch $link";
              }
            },
          )
        : CircularProgressIndicatorExtended(
            label: Text("Loading content"),
          );
  }
}

class SelectableWidgetFactory extends WidgetFactory with SelectableTextFactory {
  @override
  SelectionChangedCallback? get selectableTextOnChanged => (selection, cause) {
        // do something when the selection changes
      };
}

class CircularProgressIndicatorExtended extends StatelessWidget {
  CircularProgressIndicatorExtended({
    Key? key,
    this.label,
    this.size = 18,
  }) : super(key: key);

  final Widget? label;
  final double size;

  @override
  Widget build(BuildContext context) {
    var theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        SizedBox(
          height: size,
          width: size,
          child: CircularProgressIndicator(
            valueColor:
                new AlwaysStoppedAnimation<Color>(theme.colorScheme.secondary),
            strokeWidth: 2,
          ),
        ),
      ]..addAll(label != null
          ? [
              SizedBox(
                width: Responsive.width(12.0, context),
              ),
              label!
            ]
          : []),
    );
  }
}

class Blogthread extends StatefulWidget {
  const Blogthread(
    this.posts,
    this.CompanyName, {
    Key? key,
    this.searchQuery = '',
  }) : super(key: key);
  final List<Post>? posts;
  final String CompanyName;
  final String searchQuery;
  @override
  _BlogthreadState createState() => _BlogthreadState();
}

class _BlogthreadState extends State<Blogthread> {
  late Set<int> expandedIndices = _initialExpandedIndices();

  Set<int> _initialExpandedIndices() {
    final posts = widget.posts ?? const <Post>[];
    if (widget.searchQuery.trim().length < 3) return {0};
    return posts
        .asMap()
        .entries
        .where(
          (entry) =>
              entry.value is ApiBlogPost &&
              apiBlogPostMatchesQuery(
                entry.value as ApiBlogPost,
                widget.searchQuery,
              ),
        )
        .map((entry) => entry.key)
        .toSet();
  }

  String extractDepartmentName(String title) {
    final openBracket = title.lastIndexOf('[');
    final closeBracket = title.lastIndexOf(']');
    if (openBracket >= 0 && closeBracket > openBracket) {
      return title.substring(openBracket + 1, closeBracket).trim();
    }
    if (title.contains('|')) {
      return title.split('|')[1].trim();
    }
    return '';
  }

  String extractSubject(String title) {
    final openBracket = title.lastIndexOf('[');
    final closeBracket = title.lastIndexOf(']');
    if (openBracket >= 0 && closeBracket > openBracket) {
      return title.substring(openBracket + 1, closeBracket).trim();
    }
    if (title.contains('|')) {
      final parts = title.split('|');
      return parts.length > 1 ? parts[1].trim() : title.trim();
    }
    return title.trim();
  }

  @override
  Widget build(BuildContext context) {
    final posts = widget.posts ?? <Post>[];
    return Container(
        margin: const EdgeInsets.only(left: 15, right: 16, bottom: 16),
        child: Stack(children: [
          Positioned(
            left: Responsive.width(24.0, context),
            top: Responsive.height(12.0, context),
            bottom: Responsive.height(4.0, context),
            child: Container(
              width: Responsive.width(1.0, context),
              decoration: BoxDecoration(
                color: Color.fromRGBO(48, 111, 220, 1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Column(
            children: [
              Container(
                  margin: const EdgeInsets.only(
                    left: 1,
                    right: 1,
                  ),
                  child: Row(children: [
                    Container(
                      height: Responsive.height(48.0, context),
                      width: Responsive.width(48.0, context),
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(48, 111, 220, 1),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: SvgPicture.asset(
                        'assets/blogs/briefcase.svg',
                        height: 24,
                        width: 24,
                        fit: BoxFit.none,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          RichText(
                            text: highlight(
                              widget.CompanyName,
                              widget.searchQuery,
                              context,
                              baseStyle: const TextStyle(
                                fontSize: 20,
                                fontFamily: 'DM Sans',
                                fontWeight: FontWeight.w700,
                                height: 1,
                                color: Colors.black,
                              ),
                            ),
                          ),
                          RichText(
                            text: highlight(
                              extractDepartmentName(
                                posts.isNotEmpty
                                    ? (posts.first.title ?? '')
                                    : '',
                              ),
                              widget.searchQuery,
                              context,
                              baseStyle: const TextStyle(
                                fontSize: 16,
                                fontFamily: 'DM Sans',
                                fontWeight: FontWeight.w700,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        ])),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 40,
                      height: 48,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(2),
                          onTap: () {},
                          child: Center(
                            child: SvgPicture.asset(
                              'assets/blogs/external-link.svg',
                              height: 24,
                              width: 24,
                              fit: BoxFit.none,
                            ),
                          ),
                        ),
                      ),
                    )
                  ])),
              const SizedBox(height: 12),
              if (posts.isNotEmpty) _buildSharedCard(context, posts),
            ],
          ),
        ]));
  }

  Widget _buildSharedCard(BuildContext context, List<Post> posts) {
    return Container(
      margin: const EdgeInsets.only(left: 19),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(48, 111, 220, 1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          margin: const EdgeInsets.only(left: 6),
          width: double.infinity,
          decoration: const BoxDecoration(
            color: Color.fromRGBO(239, 239, 239, 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < posts.length; i++) ...[
                Companywiseblog(
                  post: posts[i],
                  isExpanded: expandedIndices.contains(i),
                  subject: extractSubject(posts[i].title ?? ''),
                  searchQuery: widget.searchQuery,
                  onToggle: () {
                    setState(() {
                      if (expandedIndices.contains(i)) {
                        expandedIndices.remove(i);
                      } else {
                        expandedIndices.add(i);
                      }
                    });
                  },
                ),
                if (i != posts.length - 1)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color.fromRGBO(0, 0, 0, 0.08),
                    indent: 18,
                    endIndent: 16,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class Companywiseblog extends StatelessWidget {
  final Post? post;
  final bool isExpanded;
  final String subject;
  final String searchQuery;
  final VoidCallback onToggle;
  final bool isMention;

  const Companywiseblog({
    Key? key,
    required this.post,
    required this.isExpanded,
    required this.subject,
    this.searchQuery = '',
    required this.onToggle,
    this.isMention = false,
  }) : super(key: key);

  String htmlToPlainText(String htmlData) {
    final document = html_parser.parse(htmlData);
    return document.body?.text ?? '';
  }

  @override
  Widget build(BuildContext context) {
    if (!isExpanded) {
      return InkWell(
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: RichText(
                  text: highlight(subject, searchQuery, context),
                ),
              ),
              Transform.rotate(
                angle: 0,
                child: SvgPicture.asset(
                  'assets/blogs/chevron-right.svg',
                  height: 20,
                  width: 20,
                  fit: BoxFit.none,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(left: 18, right: 16, top: 16, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Builder(builder: (context) {
            final bool showNew = isPostNew(post);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      RichText(
                        text: highlight(subject, searchQuery, context),
                      ),
                      if (showNew)
                        const BlogTagPill(
                          label: 'New',
                          color: Color.fromRGBO(104, 189, 0, 1),
                        ),
                      if (isMention)
                        const BlogTagPill(
                          label: 'Mention',
                          color: Color.fromRGBO(255, 171, 81, 1),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: onToggle,
                  child: Transform.rotate(
                    angle: math.pi,
                    child: SvgPicture.asset(
                      'assets/blogs/chevron-right.svg',
                      height: 24,
                      width: 24,
                      fit: BoxFit.none,
                    ),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 4),
          Text(
            post?.published ?? "",
            style: TextStyle(
              fontSize: 14,
              fontFamily: 'DM Sans',
              fontWeight: FontWeight.w700,
              color: const Color.fromRGBO(48, 111, 220, 1),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            child: CommonHtml(
              data: highlightHtml(post?.content ?? '', searchQuery),
              defaultTextStyle:
                  Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
      ),
    );
  }
}

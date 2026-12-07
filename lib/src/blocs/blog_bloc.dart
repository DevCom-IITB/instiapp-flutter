import 'dart:async';
import 'dart:collection';
import 'package:InstiApp/src/api/model/post.dart';
import 'package:InstiApp/src/api/model/blog_api.dart';
import 'package:InstiApp/src/api/request/chatbotlog_request.dart';
import 'package:InstiApp/src/blocs/ia_bloc.dart';
import 'package:InstiApp/src/utils/demo_data.dart';
import 'package:flutter/foundation.dart';
import 'package:rxdart/rxdart.dart';
import 'package:markdown/markdown.dart' as markdown;
import 'dart:math';

enum PostType { Placement, Training, NewsArticle, External, Query, ChatBot }

class PostBloc {
  // Streams
  ValueStream<UnmodifiableListView<Post>> get blog => _blogSubject.stream;
  final _blogSubject = BehaviorSubject<UnmodifiableListView<Post>>();

  ValueStream<UnmodifiableListView<BlogThread>> get threads =>
      _threadsSubject.stream;
  final _threadsSubject =
      BehaviorSubject<UnmodifiableListView<BlogThread>>.seeded(
    UnmodifiableListView<BlogThread>(const []),
  );
  ValueStream<bool> get threadsLoading => _threadLoadingSubject.stream;
  final _threadLoadingSubject = BehaviorSubject<bool>.seeded(false);
  ValueStream<String?> get threadError => _threadErrorSubject.stream;
  final _threadErrorSubject = BehaviorSubject<String?>.seeded(null);

  ValueStream<BlogFiltersResponse?> get blogFilterOptions =>
      _blogFilterOptionsSubject.stream;
  final _blogFilterOptionsSubject =
      BehaviorSubject<BlogFiltersResponse?>.seeded(null);
  ValueStream<bool> get blogFiltersLoading => _blogFiltersLoadingSubject.stream;
  final _blogFiltersLoadingSubject = BehaviorSubject<bool>.seeded(false);
  ValueStream<String?> get blogFiltersError => _blogFiltersErrorSubject.stream;
  final _blogFiltersErrorSubject = BehaviorSubject<String?>.seeded(null);

  ValueStream<UnmodifiableListView<Map<String, String>>> get categories =>
      _blogSubject1.stream;
  final _blogSubject1 =
      BehaviorSubject<UnmodifiableListView<Map<String, String>>>();

  Sink<int> get inPostIndex => _indexController.sink;
  PublishSubject<int> _indexController = PublishSubject<int>();

  // Params
  int _noOfPostsPerPage = 20;
  String _query = "";
  int _postRequestGeneration = 0;
  String get query => _query;
  set query(String value) {
    if (value != _query) {
      _postRequestGeneration += 1;
      _query = value;
    }
  }

  // parent bloc
  InstiAppBloc bloc;

  // Training or Placement or News Article or External
  PostType postType;

  // For categories
  String category = "";
  Set<String> selectedBlogDomains = <String>{};
  Set<String> selectedBlogCategories = <String>{};
  Set<String> selectedBlogCompanies = <String>{};
  String? blogFromDate;
  String? blogToDate;
  bool _hasLoadedBlogFilterOptions = false;

  PostBloc(this.bloc, {required this.postType}) {
    // if (postType == PostType.Query) {
    //   _setCategories();
    // }
    _setIndexListener();
  }

  Future<void> loadBlogFilters({bool force = false}) async {
    if (_blogFiltersLoadingSubject.value ||
        (!force && _hasLoadedBlogFilterOptions)) {
      return;
    }

    _blogFiltersLoadingSubject.add(true);
    _blogFiltersErrorSubject.add(null);
    try {
      final filters = bloc.currSession?.user == 'demouser'
          ? const BlogFiltersResponse()
          : postType == PostType.Placement
              ? await bloc.client.getPlacementBlogFilters(
                  bloc.getSessionIdHeader(),
                )
              : await bloc.client.getInternshipBlogFilters(
                  bloc.getSessionIdHeader(),
                );
      _blogFilterOptionsSubject.add(filters);
      _hasLoadedBlogFilterOptions = true;
    } catch (error) {
      _blogFiltersErrorSubject.add(error.toString());
    } finally {
      _blogFiltersLoadingSubject.add(false);
    }
  }

  void setBlogFilters({
    required Set<String> domains,
    required Set<String> categories,
    required Set<String> companies,
    required String? fromDate,
    required String? toDate,
  }) {
    final filtersChanged = !_sameValues(selectedBlogDomains, domains) ||
        !_sameValues(selectedBlogCategories, categories) ||
        !_sameValues(selectedBlogCompanies, companies) ||
        blogFromDate != fromDate ||
        blogToDate != toDate;
    if (!filtersChanged) return;

    selectedBlogDomains = Set<String>.of(domains);
    selectedBlogCategories = Set<String>.of(categories);
    selectedBlogCompanies = Set<String>.of(companies);
    blogFromDate = fromDate;
    blogToDate = toDate;
    _postRequestGeneration += 1;
  }

  bool _sameValues(Set<String> left, Set<String> right) =>
      left.length == right.length && left.containsAll(right);

  bool get _hasActiveBlogFilters =>
      selectedBlogDomains.isNotEmpty ||
      selectedBlogCategories.isNotEmpty ||
      selectedBlogCompanies.isNotEmpty ||
      blogFromDate != null ||
      blogToDate != null;

  Map<String, dynamic> _blogFilterQueryParameters({
    int? page,
    String? searchQuery,
    String? companySlug,
  }) {
    final queryParameters = blogFilterQueryParameters(
      page: page,
      query: searchQuery,
      domains: selectedBlogDomains,
      categories: postType == PostType.Training
          ? selectedBlogCategories
          : const <String>[],
      companies: selectedBlogCompanies,
      fromDate: blogFromDate,
      toDate: blogToDate,
    );
    if (companySlug != null) {
      final companies = <String>{
        if (queryParameters['company'] is List<String>)
          ...(queryParameters['company'] as List<String>),
        companySlug,
      };
      queryParameters['company'] = companies.toList();
    }
    return queryParameters;
  }

  get context => null;

  void _setIndexListener() {
    _indexController.stream
        .bufferTime(Duration(milliseconds: 500))
        .where((batch) => batch.isNotEmpty)
        .listen(_handleIndexes);
  }

  final _fetchPages = <int, List<Post>>{};
  final _pagesBeingFetched = Set<int>();

  final _searchFetchPages = <int, List<Post>>{};
  final _searchPagesBeingFetched = Set<int>();
  int _threadPage = 1;
  bool _threadsLoading = false;
  bool _hasMoreThreads = true;
  int _threadRequestId = 0;
  String _threadSearchQuery = '';
  int _searchPostsPage = 1;
  int _searchThreadsPage = 1;
  bool _hasMoreSearchPosts = true;
  bool _hasMoreSearchThreads = true;
  final Map<String, Set<String>> _matchedPostIdsByCompany = {};
  final Map<String, List<BlogThread>> _searchCompanyThreads = {};
  final Map<String, BlogThread> _searchMetadataThreads = {};

  static final month = [
    "Jan",
    "Feb",
    "Mar",
    "Apr",
    "May",
    "Jun",
    "Jul",
    "Aug",
    "Sept",
    "Oct",
    "Nov",
    "Dec"
  ];
  static final week = ["Mon", "Tue", "Wed", "Thur", "Fri", "Sat", "Sun"];
  String dateTimeFormatter(String pub) {
    final parsed = DateTime.tryParse(pub);
    if (parsed == null) return pub;
    var dt = parsed.toLocal();
    return "${week[dt.weekday - 1]}, ${month[dt.month - 1]} ${dt.day.toString()}${dt.year == DateTime.now().year ? "" : (" " + dt.year.toString())}, ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}";
  }

  Future<List<Post>> getBlogPage(int page, {String? queryOverride}) async {
    final requestQuery = queryOverride ?? query;
    var httpGetFunc = {
      PostType.Placement: bloc.client.getPlacementBlogFeed,
      PostType.External: bloc.client.getExternalBlogFeed,
      PostType.Training: bloc.client.getTrainingBlogFeed,
      PostType.NewsArticle: bloc.client.getNews,
      PostType.Query: bloc.client.getQueries,
      PostType.ChatBot: bloc.clientChatBot.getAnswers,
    }[postType];
    var posts;
    if (bloc.currSession?.user != 'demouser') {
      if (postType == PostType.Placement) {
        final searchQuery = requestQuery.trim();
        final pageResponse = await bloc.client.getPlacementBlogPosts(
          bloc.getSessionIdHeader(),
          _blogFilterQueryParameters(
            page: page + 1,
            searchQuery: searchQuery.length >= 3 ? searchQuery : null,
          ),
        );
        posts = pageResponse.results;
      } else if (postType == PostType.Training) {
        final searchQuery = requestQuery.trim();
        final pageResponse = await bloc.client.getInternshipBlogPosts(
          bloc.getSessionIdHeader(),
          _blogFilterQueryParameters(
            page: page + 1,
            searchQuery: searchQuery.length >= 3 ? searchQuery : null,
          ),
        );
        posts = pageResponse.results;
      } else if (postType == PostType.Query)
        posts = await httpGetFunc!(
            bloc.getSessionIdHeader(), requestQuery, category);
      else if (postType == PostType.ChatBot) if (query.isEmpty)
        posts = List<ChatBot>.generate(
            1,
            (index) => ChatBot(
                "0", "0", null, "ChatBot", "Ask your queries here!", null,
                body: "Ask your queries here!"));
      else
        posts = await httpGetFunc!(query);
      else
        posts = await httpGetFunc!(bloc.getSessionIdHeader(),
            page * _noOfPostsPerPage, _noOfPostsPerPage, requestQuery);
    } else {
      posts = await _getDemoPosts(page, httpGetFunc, requestQuery);
    }
    var tableParse = markdown.TableSyntax();
    if (postType == PostType.ChatBot && query.isNotEmpty)
      posts = List<ChatBot>.generate(
          2,
          (index) => ChatBot(index.toString(), "", posts.data[2 * index + 1],
              "Answer " + index.toString(), posts.data[2 * index], null,
              body: query));

    posts.forEach((p) {
      _formatApiPostTitle(p);
      if (postType == PostType.ChatBot)
        p.content = markdown.markdownToHtml(
            p.content.split('\n').map((s) => s.trimRight()).toList().join('\n'),
            blockSyntaxes: [tableParse]);
      else
        p.content = markdown.markdownToHtml(
            p.content.split('\n').map((s) => s.trimRight()).toList().join('\n'),
            blockSyntaxes: [tableParse]);
      if (postType != PostType.Query && postType != PostType.ChatBot)
        p.published = dateTimeFormatter(p.published);
    });
    return posts;
  }

  Future<List<Post>> _getDemoPosts(
    int page,
    Function? httpGetFunc,
    String requestQuery,
  ) async {
    List<Post> posts = [];
    switch (postType) {
      case PostType.Placement:
        posts = placementPosts();
        break;
      case PostType.Training:
        posts = trainingPosts();
        break;
      case PostType.NewsArticle:
        posts = posts = await httpGetFunc!(bloc.getSessionIdHeader(),
            page * _noOfPostsPerPage, _noOfPostsPerPage, requestQuery);
        break;
      case PostType.External:
        posts = externalBlogPosts();
        break;
      case PostType.Query:
        posts = queryPosts();
        break;
      case PostType.ChatBot:
        posts = queryPosts();
        break;
    }
    if (requestQuery.trim().length >= 3 &&
        (postType == PostType.Placement || postType == PostType.Training)) {
      final normalizedQuery = requestQuery.trim().toLowerCase();
      posts = posts
          .where(
            (post) => '${post.title ?? ''}\n${post.content ?? ''}'
                .toLowerCase()
                .contains(normalizedQuery),
          )
          .skip(page * _noOfPostsPerPage)
          .take(_noOfPostsPerPage)
          .toList();
    }
    return posts;
  }

  Future<void> refreshThreads({
    bool force = false,
    String searchQuery = '',
  }) async {
    if (!force && _threadsLoading) return;
    final requestId = ++_threadRequestId;
    final normalizedSearchQuery = searchQuery.trim();
    _threadSearchQuery =
        normalizedSearchQuery.length >= 3 ? normalizedSearchQuery : '';
    _threadPage = 1;
    _resetThreadSearch();
    _threadsLoading = true;
    _threadLoadingSubject.add(true);
    _threadErrorSubject.add(null);
    _hasMoreThreads = true;
    _threadsSubject.add(UnmodifiableListView<BlogThread>(const []));

    try {
      late final List<BlogThread> threads;
      final isSearchingThreads = _threadSearchQuery.length >= 3;
      if (isSearchingThreads) {
        var searchResults = <BlogThread>[];
        do {
          searchResults = await _loadNextThreadSearchPage(requestId);
        } while (searchResults.isEmpty &&
            _hasMoreThreads &&
            requestId == _threadRequestId);
        threads = searchResults;
        if (requestId != _threadRequestId) return;
        _threadPage = 1;
      } else {
        final page = await _fetchThreadPage(1);
        if (requestId != _threadRequestId) return;
        threads = page.results;
        _threadPage = 2;
        _hasMoreThreads = page.next != null;
      }
      if (!isSearchingThreads) _prepareThreadPosts(threads);
      final sortedThreads = sortBlogThreadsByLatestPostDate(threads);
      _logThreadOrder(
        _threadSearchQuery.isEmpty ? 'page 1' : 'search results',
        sortedThreads,
      );
      _threadsSubject.add(
        UnmodifiableListView<BlogThread>(sortedThreads),
      );
    } catch (error) {
      if (requestId == _threadRequestId) {
        _threadErrorSubject.add(error.toString());
      }
    } finally {
      if (requestId == _threadRequestId) {
        _threadsLoading = false;
        _threadLoadingSubject.add(false);
      }
    }
  }

  void _resetThreadSearch() {
    _searchPostsPage = 1;
    _searchThreadsPage = 1;
    _hasMoreSearchPosts = true;
    _hasMoreSearchThreads = true;
    _matchedPostIdsByCompany.clear();
    _searchCompanyThreads.clear();
    _searchMetadataThreads.clear();
  }

  Future<List<BlogThread>> _loadNextThreadSearchPage(int requestId) async {
    final shouldFetchPosts = _hasMoreSearchPosts;
    final shouldFetchThreads = _hasMoreSearchThreads;
    final postsFuture = shouldFetchPosts
        ? _fetchBlogPostsPage(_searchPostsPage, _threadSearchQuery)
        : Future<BlogPostsPage?>.value();
    final threadsFuture = shouldFetchThreads
        ? _fetchThreadPage(
            _searchThreadsPage,
            searchQuery: _threadSearchQuery,
          )
        : Future<BlogThreadsPage?>.value();

    final pages = await Future.wait<Object?>([postsFuture, threadsFuture]);
    if (requestId != _threadRequestId) return const [];

    final postsPage = pages[0] as BlogPostsPage?;
    if (postsPage != null) {
      for (final post in postsPage.results) {
        final postId = post.id;
        if (post.companySlug.isEmpty || postId == null || postId.isEmpty) {
          continue;
        }
        _matchedPostIdsByCompany
            .putIfAbsent(post.companySlug, () => <String>{})
            .add(postId);
      }
      _hasMoreSearchPosts = postsPage.next != null;
      _searchPostsPage += 1;
    }

    final threadPage = pages[1] as BlogThreadsPage?;
    if (threadPage != null) {
      _prepareThreadPosts(threadPage.results);
      for (final thread in threadPage.results) {
        _searchMetadataThreads[_threadKey(thread)] = thread;
      }
      _hasMoreSearchThreads = threadPage.next != null;
      _searchThreadsPage += 1;
    }

    final slugsToFetch = _matchedPostIdsByCompany.keys
        .where((slug) => !_searchCompanyThreads.containsKey(slug))
        .toList();
    for (var start = 0; start < slugsToFetch.length; start += 4) {
      final companyBatch = slugsToFetch.skip(start).take(4).toList();
      final companyThreadLists = await Future.wait(
        companyBatch.map((slug) => _fetchCompanyThreads(slug, requestId)),
      );
      if (requestId != _threadRequestId) return const [];
      for (var index = 0; index < companyBatch.length; index++) {
        _searchCompanyThreads[companyBatch[index]] = companyThreadLists[index];
      }
    }

    final matchingThreads = <String, BlogThread>{}
      ..addAll(_searchMetadataThreads);
    for (final entry in _searchCompanyThreads.entries) {
      for (final thread in filterBlogThreadsByMatchedPostIds(
        entry.value,
        {entry.key: _matchedPostIdsByCompany[entry.key] ?? <String>{}},
      )) {
        matchingThreads[_threadKey(thread)] = thread;
      }
    }

    _hasMoreThreads = _hasMoreSearchPosts || _hasMoreSearchThreads;
    return sortBlogThreadsByLatestPostDate(matchingThreads.values.toList());
  }

  Future<List<BlogThread>> _fetchCompanyThreads(
    String companySlug,
    int requestId,
  ) async {
    final threads = <BlogThread>[];
    var pageNumber = 1;
    var hasMorePages = true;
    while (hasMorePages) {
      final page = await _fetchThreadPage(
        pageNumber,
        companySlug: companySlug,
      );
      if (requestId != _threadRequestId) return const [];
      _prepareThreadPosts(page.results);
      threads.addAll(page.results);
      hasMorePages = page.next != null;
      pageNumber += 1;
    }
    return threads;
  }

  String _threadKey(BlogThread thread) =>
      '${thread.companySlug}:${thread.id}:${thread.latestPostDate}';

  Future<BlogPostsPage> _fetchBlogPostsPage(
    int pageNumber,
    String searchQuery,
  ) {
    final queryParameters = _blogFilterQueryParameters(
      page: pageNumber,
      searchQuery: searchQuery,
    );
    return postType == PostType.Placement
        ? bloc.client.getPlacementBlogPosts(
            bloc.getSessionIdHeader(),
            queryParameters,
          )
        : bloc.client.getInternshipBlogPosts(
            bloc.getSessionIdHeader(),
            queryParameters,
          );
  }

  Future<BlogThreadsPage> _fetchThreadPage(
    int pageNumber, {
    String? companySlug,
    String? searchQuery,
  }) {
    final queryParameters = _blogFilterQueryParameters(
      page: pageNumber,
      companySlug: companySlug,
      searchQuery: searchQuery,
    );
    return postType == PostType.Placement
        ? bloc.client.getPlacementBlogThreads(
            bloc.getSessionIdHeader(),
            queryParameters,
          )
        : bloc.client.getInternshipBlogThreads(
            bloc.getSessionIdHeader(),
            queryParameters,
          );
  }

  Future<void> loadMoreThreads() async {
    if (_threadsLoading || !_hasMoreThreads) {
      return;
    }
    final requestId = _threadRequestId;
    _threadsLoading = true;
    _threadLoadingSubject.add(true);
    _threadErrorSubject.add(null);

    try {
      if (_threadSearchQuery.isNotEmpty) {
        final searchResults = await _loadNextThreadSearchPage(requestId);
        if (requestId != _threadRequestId) return;
        final current = _threadsSubject.value.toList();
        final combined = <String, BlogThread>{
          for (final thread in current) _threadKey(thread): thread,
          for (final thread in searchResults) _threadKey(thread): thread,
        };
        final sortedThreads =
            sortBlogThreadsByLatestPostDate(combined.values.toList());
        _logThreadOrder(
          'search through posts page ${_searchPostsPage - 1} and '
          'threads page ${_searchThreadsPage - 1}',
          sortedThreads,
        );
        _threadsSubject.add(
          UnmodifiableListView<BlogThread>(sortedThreads),
        );
        return;
      }

      final page = await _fetchThreadPage(_threadPage);
      if (requestId != _threadRequestId) return;
      _prepareThreadPosts(page.results);
      final current = _threadsSubject.value.toList();
      current.addAll(page.results);
      final sortedThreads = sortBlogThreadsByLatestPostDate(current);
      _logThreadOrder('through page $_threadPage', sortedThreads);
      _threadsSubject.add(
        UnmodifiableListView<BlogThread>(sortedThreads),
      );
      _threadPage += 1;
      _hasMoreThreads = page.next != null;
    } catch (error) {
      if (requestId == _threadRequestId) {
        _threadErrorSubject.add(error.toString());
      }
    } finally {
      if (requestId == _threadRequestId) {
        _threadsLoading = false;
        _threadLoadingSubject.add(false);
      }
    }
  }

  void _logThreadOrder(String source, List<BlogThread> threads) {
    if (!kDebugMode) return;
    for (var index = 0; index < threads.length; index++) {
      final thread = threads[index];
      final rawDate = thread.latestPostDate;
      final parsedDate = DateTime.tryParse(rawDate);
      final dateStatus = parsedDate == null
          ? (rawDate.isEmpty ? 'EMPTY' : 'UNPARSEABLE')
          : parsedDate.toIso8601String();
      debugPrint(
        '[BlogThreads][$source] position=${index + 1}/${threads.length} '
        'id=${thread.id} company="${thread.companyName}" '
        'newest_post_published="$rawDate" '
        'last_post_date="${thread.lastPostDate}" parsed=$dateStatus',
      );
    }
  }

  void _prepareThreadPosts(List<BlogThread> threads) {
    final tableParse = markdown.TableSyntax();
    for (final thread in threads) {
      for (final post in thread.posts) {
        _formatApiPostTitle(post);
        post.content = markdown.markdownToHtml(
          post.content
                  ?.split('\n')
                  .map((line) => line.trimRight())
                  .join('\n') ??
              '',
          blockSyntaxes: [tableParse],
        );
        post.published = dateTimeFormatter(post.published ?? '');
      }
    }
  }

  void _formatApiPostTitle(Post post) {
    if (postType == PostType.Training && post is ApiBlogPost) {
      post.title = post.internshipDisplayTitle;
    }
  }

  void setCategories() async {
    List<String?> listCategories;
    listCategories =
        await bloc.client.getQueryCategories(bloc.getSessionIdHeader());

    List<Map<String, String>> categories = [];
    listCategories.forEach((val) {
      if (val != null) {
        categories.add({'value': val, 'name': val});
      }
    });
    _blogSubject1.add(UnmodifiableListView<Map<String, String>>(categories));
  }

  void _handleIndexes(List<int> indexes) {
    final requestGeneration = _postRequestGeneration;
    final requestQuery = query;
    final useSearchPages =
        query.isNotEmpty || category.isNotEmpty || _hasActiveBlogFilters;
    var pages = useSearchPages ? _searchFetchPages : _fetchPages;
    var pagesBeingFetched =
        useSearchPages ? _searchPagesBeingFetched : _pagesBeingFetched;
    indexes.forEach((int index) {
      final int pageIndex = ((index + 1) ~/ _noOfPostsPerPage);

      // check if the page has already been fetched
      if (!pages.containsKey(pageIndex)) {
        // the page has NOT yet been fetched, so we need to
        // fetch it from Internet
        // (except if we are already currently fetching it)
        if (!pagesBeingFetched.contains(pageIndex)) {
          // Remember that we are fetching it
          pagesBeingFetched.add(pageIndex);
          // Fetch it
          getBlogPage(pageIndex, queryOverride: requestQuery)
              .then((List<Post> fetchedPage) => _handleFetchedPage(
                    fetchedPage,
                    pageIndex,
                    requestGeneration,
                  ));
        }
      }
    });
  }

  ///
  /// Once a page has been fetched from Internet, we need to
  /// 1) record it
  /// 2) notify everyone who might be interested in knowing it
  ///
  void _handleFetchedPage(
    List<Post> page,
    int pageIndex,
    int requestGeneration,
  ) {
    if (requestGeneration != _postRequestGeneration) return;
    final useSearchPages =
        query.isNotEmpty || category.isNotEmpty || _hasActiveBlogFilters;
    var pages = useSearchPages ? _searchFetchPages : _fetchPages;
    var pagesBeingFetched =
        useSearchPages ? _searchPagesBeingFetched : _pagesBeingFetched;

    // Remember the page
    pages[pageIndex] = page;
    // Remove it from the ones being fetched
    pagesBeingFetched.remove(pageIndex);

    // Notify anyone interested in getting access to the content
    // of all pages... however, we need to only return the pages
    // which respect the sequence (since MovieCard are in sequence)
    // therefore, we need to iterate through the pages that are
    // actually fetched and stop if there is a gap.
    List<Post> posts = <Post>[];
    List<int> pageIndexes = pages.keys.toList();

    final int minPageIndex = pageIndexes.reduce(min);
    final int maxPageIndex = pageIndexes.reduce(max);

    // If the first page being fetched does not correspond to the first one, skip
    // and as soon as it will become available, it will be time to notify
    if (minPageIndex == 0) {
      for (int i = 0; i <= maxPageIndex; i++) {
        if (!pages.containsKey(i)) {
          // As soon as there is a hole, stop
          break;
        }
        // Add the list of fetched posts to the list
        var temp = pages[i];
        if (temp != null) {
          posts.addAll(temp);
        }
      }
    }

    if (pages[maxPageIndex]!.length < _noOfPostsPerPage) {
      posts.add(Post());
    }

    // Only notify when there are posts
    if (posts.length > 0) {
      _blogSubject.add(UnmodifiableListView<Post>(posts));
    }
  }

  Future refresh({
    bool force = false,
    bool refreshThreadList = true,
  }) async {
    if (force) _postRequestGeneration += 1;
    _indexController.close();

    _searchFetchPages.clear();
    _searchPagesBeingFetched.clear();

    List<Post> posts = <Post>[];
    if (force) {
      _fetchPages.clear();
      _pagesBeingFetched.clear();
    } else if (_fetchPages.isNotEmpty &&
        query.isEmpty &&
        category.isEmpty &&
        !_hasActiveBlogFilters) {
      List<int> pageIndexes = _fetchPages.keys.toList();

      final int minPageIndex = pageIndexes.reduce(min);
      final int maxPageIndex = pageIndexes.reduce(max);

      if (minPageIndex == 0) {
        for (int i = 0; i <= maxPageIndex; i++) {
          if (!_fetchPages.containsKey(i)) {
            // As soon as there is a hole, stop
            break;
          }
          posts.addAll(_fetchPages[i]!);
        }
      }
      if (postType == PostType.Query) {
        posts.add(Post());
      }
    }

    _blogSubject.add(UnmodifiableListView(posts));

    _indexController = PublishSubject<int>();
    _setIndexListener();
    if (refreshThreadList &&
        (postType == PostType.Placement || postType == PostType.Training)) {
      await refreshThreads(
        force: force,
        searchQuery: query.trim().length >= 3 ? query.trim() : '',
      );
    }
  }

  Future<void> loadPostById(String postId) async {
    if (query.isNotEmpty || category.isNotEmpty || _hasActiveBlogFilters) {
      return;
    }
    final requestGeneration = _postRequestGeneration;

    try {
      for (int pageIndex = 0; pageIndex < 100; pageIndex++) {
        List<Post>? page = _fetchPages[pageIndex];
        if (page == null) {
          page = await getBlogPage(pageIndex);
          if (requestGeneration != _postRequestGeneration) return;
          _handleFetchedPage(page, pageIndex, requestGeneration);
        }

        if (page.any((post) => post.id == postId) ||
            page.length < _noOfPostsPerPage) {
          return;
        }
      }
    } catch (error) {
      // The paginated blog API answers past the last page with an error.
      debugPrint('Could not load blog post $postId: $error');
    }
  }

  Future updateUserReaction(NewsArticle article, int reaction) async {
    String sel = "$reaction";
    int sendReaction = article.userReaction == reaction ? -1 : reaction;
    await bloc.client.updateUserNewsReaction(
        bloc.getSessionIdHeader(), article.id!, sendReaction);
    if (article.userReaction == -1) {
      article.userReaction = sendReaction;
      var x = article.reactionCount![sel];
      if (x != null) {
        x += 1;
        article.reactionCount![sel] = x;
      }
    } else if (article.userReaction != reaction) {
      var x = article.reactionCount!["${article.userReaction}"];
      var y = article.reactionCount![sel];
      if (x != null && y != null) {
        x -= 1;
        y += 1;
        article.reactionCount!["${article.userReaction}"] = x;
        article.userReaction = sendReaction;
        article.reactionCount![sel] = y;
      }
    } else {
      article.userReaction = -1;
      var x = article.reactionCount![sel];
      if (x != null) {
        x -= 1;
        article.reactionCount![sel] = x;
      }
    }
    return Future.delayed(Duration(milliseconds: 0));
  }

  Future updateUserReactionChatBot(ChatBot article, int reaction) async {
    // int sendReaction = article.userReaction == reaction ? -1 : reaction;
    await bloc.client.updateUserChatBotReaction(bloc.getSessionIdHeader(),
        ChatBotLogRequest(article.body!, article.content!, reaction));
    return Future.delayed(Duration(milliseconds: 0));
  }

  void setState(Null Function() param0) {}
}

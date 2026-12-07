import 'package:InstiApp/src/api/model/post.dart';

class BlogCompanyOption {
  final String companyName;
  final String companySlug;

  const BlogCompanyOption({
    required this.companyName,
    required this.companySlug,
  });

  factory BlogCompanyOption.fromJson(Map<String, dynamic> json) =>
      BlogCompanyOption(
        companyName: json['company_name'] as String? ?? '',
        companySlug: json['company_slug'] as String? ?? '',
      );
}

class BlogFiltersResponse {
  final List<String> domains;
  final List<String> categories;
  final List<BlogCompanyOption> companies;

  const BlogFiltersResponse({
    this.domains = const [],
    this.categories = const [],
    this.companies = const [],
  });

  factory BlogFiltersResponse.fromJson(Map<String, dynamic> json) =>
      BlogFiltersResponse(
        domains: (json['domains'] as List<dynamic>? ?? []).cast<String>(),
        categories: (json['categories'] as List<dynamic>? ?? []).cast<String>(),
        companies: (json['companies'] as List<dynamic>? ?? [])
            .map((item) =>
                BlogCompanyOption.fromJson(item as Map<String, dynamic>))
            .toList(),
      );
}

Map<String, dynamic> blogFilterQueryParameters({
  int? page,
  String? query,
  Iterable<String> domains = const [],
  Iterable<String> categories = const [],
  Iterable<String> companies = const [],
  String? fromDate,
  String? toDate,
}) {
  return {
    if (page != null) 'page': page,
    if (domains.isNotEmpty) 'domain': domains.toList(),
    if (categories.isNotEmpty) 'category': categories.toList(),
    if (companies.isNotEmpty) 'company': companies.toList(),
    if (fromDate != null) 'from_date': fromDate,
    if (toDate != null) 'to_date': toDate,
    if (query != null && query.isNotEmpty) 'query': query,
  };
}

class ApiBlogPost extends Post {
  final String companySlug;
  final String postType;
  final String postTypeDisplay;
  final String rawCompanyName;
  final bool pinned;
  final Map<String, dynamic> extractedData;

  ApiBlogPost({
    required String id,
    required this.companySlug,
    required this.postType,
    required this.postTypeDisplay,
    required this.rawCompanyName,
    required String published,
    required String link,
    required this.pinned,
    required this.extractedData,
    required String rawContent,
    String? title,
  }) : super(
          id: id,
          title: title ?? rawCompanyName,
          content: rawContent,
          published: published,
          link: link,
        );

  String get internshipDisplayTitle {
    final role = extractedData['role'];
    if (role is! String || role.trim().isEmpty) return rawCompanyName;
    return '$rawCompanyName [${role.trim()}]';
  }

  factory ApiBlogPost.fromJson(Map<String, dynamic> json) {
    final extractedData = Map<String, dynamic>.from(
      (json['extracted_data'] as Map?) ?? const {},
    );
    final companyName = json['raw_company_name'] as String? ?? '';
    final role = extractedData['role'] as String? ?? '';
    return ApiBlogPost(
      id: json['id']?.toString() ?? '',
      companySlug: json['company_slug'] as String? ?? '',
      postType: json['post_type'] as String? ?? '',
      postTypeDisplay: json['post_type_display'] as String? ?? '',
      rawCompanyName: companyName,
      published: json['published'] as String? ?? '',
      link: json['link'] as String? ?? '',
      pinned: json['pinned'] as bool? ?? false,
      extractedData: extractedData,
      rawContent: json['raw_content'] as String? ?? '',
      title: role.isEmpty ? companyName : '$companyName | $role',
    );
  }
}

bool apiBlogPostMatchesQuery(ApiBlogPost post, String query) {
  final normalizedQuery = query.trim().toLowerCase();
  if (normalizedQuery.length < 3) return false;

  final searchableValues = <String>[
    post.rawCompanyName,
    post.title ?? '',
    post.content ?? '',
    post.link ?? '',
    post.postType,
    post.postTypeDisplay,
    post.companySlug,
    ..._stringValues(post.extractedData),
  ];
  return searchableValues.any(
    (value) => value.toLowerCase().contains(normalizedQuery),
  );
}

Iterable<String> _stringValues(dynamic value) sync* {
  if (value is String) {
    yield value;
  } else if (value is Map) {
    for (final nestedValue in value.values) {
      yield* _stringValues(nestedValue);
    }
  } else if (value is Iterable) {
    for (final nestedValue in value) {
      yield* _stringValues(nestedValue);
    }
  }
}

class BlogThread {
  final int id;
  final String companyName;
  final String companySlug;
  final String firstPostDate;
  final String lastPostDate;
  final String latestPostDate;
  final String category;
  final String role;
  final String domain;
  final Map<String, dynamic> details;
  final List<ApiBlogPost> posts;

  const BlogThread({
    required this.id,
    required this.companyName,
    required this.companySlug,
    required this.firstPostDate,
    required this.lastPostDate,
    required this.latestPostDate,
    required this.category,
    required this.role,
    required this.domain,
    required this.details,
    required this.posts,
  });

  factory BlogThread.fromJson(Map<String, dynamic> json) {
    final posts = sortApiBlogPostsByPublished(
      (json['posts'] as List<dynamic>? ?? [])
          .map((item) => ApiBlogPost.fromJson(item as Map<String, dynamic>))
          .toList(),
    );

    return BlogThread(
      id: (json['id'] as num?)?.toInt() ?? 0,
      companyName: json['company_name'] as String? ?? '',
      companySlug: json['company_slug'] as String? ?? '',
      firstPostDate: json['first_post_date'] as String? ?? '',
      lastPostDate: json['last_post_date'] as String? ?? '',
      latestPostDate: _newestPostDate(posts),
      category: json['category'] as String? ?? '',
      role: json['role'] as String? ?? '',
      domain: json['domain'] as String? ?? '',
      details: Map<String, dynamic>.from(json)
        ..removeWhere((key, _) => const {
              'id',
              'company_name',
              'company_slug',
              'first_post_date',
              'last_post_date',
              'category',
              'role',
              'domain',
              'posts',
            }.contains(key)),
      posts: posts,
    );
  }
}

List<ApiBlogPost> sortApiBlogPostsByPublished(List<ApiBlogPost> posts) {
  final indexedPosts = posts.asMap().entries.toList()
    ..sort((left, right) {
      final leftDate = DateTime.tryParse(left.value.published ?? '');
      final rightDate = DateTime.tryParse(right.value.published ?? '');
      if (leftDate == null && rightDate == null) {
        return left.key.compareTo(right.key);
      }
      if (leftDate == null) return 1;
      if (rightDate == null) return -1;
      final byDate = rightDate.compareTo(leftDate);
      return byDate != 0 ? byDate : left.key.compareTo(right.key);
    });
  return indexedPosts.map((entry) => entry.value).toList();
}

String _newestPostDate(List<ApiBlogPost> posts) {
  for (final post in posts) {
    if (DateTime.tryParse(post.published ?? '') != null) {
      return post.published ?? '';
    }
  }
  return '';
}

List<BlogThread> splitBlogThreadByPostYear(BlogThread thread) {
  if (thread.posts.isEmpty) return [thread];

  final postsByYear = <int, List<ApiBlogPost>>{};
  final undatedPosts = <ApiBlogPost>[];
  for (final post in thread.posts) {
    final published = DateTime.tryParse(post.published ?? '');
    if (published == null) {
      undatedPosts.add(post);
      continue;
    }
    postsByYear
        .putIfAbsent(published.toLocal().year, () => <ApiBlogPost>[])
        .add(post);
  }

  final segments = postsByYear.values
      .map((posts) => _copyThreadWithPosts(thread, posts))
      .toList();
  if (undatedPosts.isNotEmpty) {
    segments.add(_copyThreadWithPosts(thread, undatedPosts));
  }
  return segments;
}

BlogThread _copyThreadWithPosts(BlogThread thread, List<ApiBlogPost> posts) {
  final sortedPosts = sortApiBlogPostsByPublished(posts);
  final datedPosts = sortedPosts
      .where((post) => DateTime.tryParse(post.published ?? '') != null)
      .toList();
  final latestDate = _newestPostDate(datedPosts);

  return BlogThread(
    id: thread.id,
    companyName: thread.companyName,
    companySlug: thread.companySlug,
    firstPostDate: thread.firstPostDate,
    lastPostDate: thread.lastPostDate,
    latestPostDate: latestDate,
    category: thread.category,
    role: thread.role,
    domain: thread.domain,
    details: thread.details,
    posts: sortedPosts,
  );
}

class BlogPostsPage {
  final int count;
  final String? next;
  final List<ApiBlogPost> results;

  const BlogPostsPage({
    this.count = 0,
    this.next,
    this.results = const [],
  });

  factory BlogPostsPage.fromJson(Map<String, dynamic> json) => BlogPostsPage(
        count: (json['count'] as num?)?.toInt() ?? 0,
        next: json['next'] as String?,
        results: (json['results'] as List<dynamic>? ?? [])
            .map((item) => ApiBlogPost.fromJson(item as Map<String, dynamic>))
            .toList(),
      );
}

class BlogThreadsPage {
  final int count;
  final String? next;
  final List<BlogThread> results;

  const BlogThreadsPage({
    this.count = 0,
    this.next,
    this.results = const [],
  });

  factory BlogThreadsPage.fromJson(Map<String, dynamic> json) =>
      BlogThreadsPage(
        count: (json['count'] as num?)?.toInt() ?? 0,
        next: json['next'] as String?,
        results: sortBlogThreadsByLatestPostDate(
          (json['results'] as List<dynamic>? ?? [])
              .map((item) => BlogThread.fromJson(item as Map<String, dynamic>))
              .expand(splitBlogThreadByPostYear)
              .toList(),
        ),
      );
}

List<BlogThread> sortBlogThreadsByLatestPostDate(List<BlogThread> threads) {
  final indexedThreads = threads.asMap().entries.toList()
    ..sort((left, right) {
      final leftDate = DateTime.tryParse(left.value.latestPostDate);
      final rightDate = DateTime.tryParse(right.value.latestPostDate);
      if (leftDate == null && rightDate == null) {
        return left.key.compareTo(right.key);
      }
      if (leftDate == null) return 1;
      if (rightDate == null) return -1;
      final byDate = rightDate.compareTo(leftDate);
      return byDate != 0 ? byDate : left.key.compareTo(right.key);
    });
  return indexedThreads.map((entry) => entry.value).toList();
}

List<BlogThread> filterBlogThreadsByPostQuery(
  List<BlogThread> threads,
  String query,
) {
  if (query.trim().length < 3) return threads;
  return threads
      .where(
        (thread) =>
            thread.posts.any((post) => apiBlogPostMatchesQuery(post, query)),
      )
      .toList();
}

List<BlogThread> filterBlogThreadsByMatchedPostIds(
  List<BlogThread> threads,
  Map<String, Set<String>> matchedPostIdsByCompany,
) {
  return threads.where((thread) {
    final matchedIds = matchedPostIdsByCompany[thread.companySlug];
    if (matchedIds == null || matchedIds.isEmpty) return false;
    return thread.posts.any((post) => matchedIds.contains(post.id));
  }).toList();
}

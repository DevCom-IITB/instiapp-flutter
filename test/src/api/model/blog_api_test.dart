import 'package:flutter_test/flutter_test.dart';
import 'package:InstiApp/src/api/model/blog_api.dart';

void main() {
  group('blog API responses', () {
    test('parses filters and company slugs', () {
      final filters = BlogFiltersResponse.fromJson({
        'domains': ['AI', 'Systems'],
        'categories': ['I1'],
        'companies': [
          {
            'company_name': 'Example Corp',
            'company_slug': 'example-corp',
          },
        ],
      });

      expect(filters.domains, ['AI', 'Systems']);
      expect(filters.categories, ['I1']);
      expect(filters.companies.single.companyName, 'Example Corp');
      expect(filters.companies.single.companySlug, 'example-corp');
    });

    test('builds repeatable blog filter query parameters', () {
      expect(
        blogFilterQueryParameters(
          page: 2,
          query: 'engineer',
          domains: ['AI', 'Systems'],
          categories: ['I1', 'I2'],
          companies: ['example-corp'],
          fromDate: '2026-01-01',
          toDate: '2026-12-31',
        ),
        {
          'page': 2,
          'query': 'engineer',
          'domain': ['AI', 'Systems'],
          'category': ['I1', 'I2'],
          'company': ['example-corp'],
          'from_date': '2026-01-01',
          'to_date': '2026-12-31',
        },
      );
      expect(blogFilterQueryParameters(page: 1), {'page': 1});
    });

    test('parses paginated posts and extracted data', () {
      final page = BlogPostsPage.fromJson({
        'count': 21,
        'next': 'https://example.test/posts/?page=2',
        'previous': null,
        'results': [
          {
            'id': 'post-uuid',
            'company_slug': 'example-corp',
            'post_type': 'IAF_OPEN',
            'post_type_display': 'IAF Open',
            'raw_company_name': 'Example Corp',
            'published': '2026-01-10T09:00:00+05:30',
            'link': 'https://example.test/post',
            'pinned': true,
            'extracted_data': {
              'role': 'Software Engineer',
              'domain': 'AI',
              'category': 'I1',
            },
            'raw_content': 'Post body',
          },
        ],
      });

      expect(page.count, 21);
      expect(page.next, 'https://example.test/posts/?page=2');
      expect(page.results.single.id, 'post-uuid');
      // Headings show only raw_company_name, even when roles were extracted.
      expect(page.results.single.title, 'Example Corp');
      expect(page.results.single.internshipDisplayTitle, 'Example Corp');
      expect(page.results.single.pinned, isTrue);
      expect(page.results.single.extractedData['category'], 'I1');
      expect(page.results.single.content, 'Post body');
    });

    test('parses company threads and nested posts', () {
      final page = BlogThreadsPage.fromJson({
        'count': 1,
        'next': null,
        'previous': null,
        'results': [
          {
            'id': 12,
            'company_name': 'Example Corp',
            'company_slug': 'example-corp',
            'first_post_date': '2026-01-10T09:00:00+05:30',
            'last_post_date': '2026-01-12T09:00:00+05:30',
            'category': 'I1',
            'role': 'Software Engineer',
            'domain': 'AI',
            'stipend': '...',
            'iaf_deadline': '2026-01-15T23:59:00+05:30',
            'posts': [
              {
                'id': 'post-uuid',
                'company_slug': 'example-corp',
                'post_type': 'IAF_OPEN',
                'post_type_display': 'IAF Open',
                'raw_company_name': 'Example Corp',
                'published': '2026-01-10T09:00:00+05:30',
                'link': 'https://example.test/post',
                'pinned': false,
                'extracted_data': {},
                'raw_content': 'Post body',
              },
            ],
          },
        ],
      });

      final thread = page.results.single;
      expect(thread.companyName, 'Example Corp');
      expect(thread.lastPostDate, '2026-01-12T09:00:00+05:30');
      expect(thread.category, 'I1');
      expect(thread.details['stipend'], '...');
      expect(thread.posts.single.postTypeDisplay, 'IAF Open');
      expect(thread.posts.single.content, 'Post body');
      expect(page.next, isNull);
    });

    test('orders nested thread posts newest first', () {
      final thread = BlogThread.fromJson({
        'id': 12,
        'posts': [
          {
            'id': 'older-post',
            'published': '2026-01-10T09:00:00+05:30',
          },
          {
            'id': 'newest-post',
            'published': '2026-01-11T09:00:00+05:30',
          },
        ],
      });

      expect(
        thread.posts.map((post) => post.id),
        ['newest-post', 'older-post'],
      );
    });

    test('orders threads by newest nested post date, newest first', () {
      final page = BlogThreadsPage.fromJson({
        'results': [
          {
            'id': 1,
            'first_post_date': '2026-11-18T09:00:00+05:30',
            'last_post_date': '',
            'posts': [
              {'published': '2026-11-02T09:00:00+05:30'},
            ],
          },
          {
            'id': 2,
            'first_post_date': '2026-11-02T09:00:00+05:30',
            'last_post_date': '',
            'posts': [
              {'published': '2026-11-18T09:00:00+05:30'},
            ],
          },
          {
            'id': 3,
            'last_post_date': '',
            'posts': [],
          },
        ],
      });

      expect(page.results.map((thread) => thread.id), [2, 1, 3]);
      expect(page.results.first.latestPostDate, '2026-11-18T09:00:00+05:30');
    });

    test('splits a company thread into one thread per post year', () {
      final page = BlogThreadsPage.fromJson({
        'results': [
          {
            'id': 42,
            'company_name': 'Example Corp',
            'company_slug': 'example-corp',
            'posts': [
              {
                'id': 'post-2025-early',
                'published': '2025-01-10T09:00:00+05:30'
              },
              {'id': 'post-2026', 'published': '2026-11-18T09:00:00+05:30'},
              {
                'id': 'post-2025-late',
                'published': '2025-12-10T09:00:00+05:30'
              },
            ],
          },
        ],
      });

      expect(page.results, hasLength(2));
      expect(page.results.map((thread) => thread.id), [42, 42]);
      expect(page.results.map((thread) => thread.latestPostDate), [
        '2026-11-18T09:00:00+05:30',
        '2025-12-10T09:00:00+05:30',
      ]);
      expect(page.results.map((thread) => thread.posts.length), [1, 2]);
    });

    test('matches keywords in post content and extracted fields', () {
      final matchingThread = BlogThread.fromJson({
        'id': 42,
        'company_slug': 'example-corp',
        'posts': [
          {
            'id': 'match',
            'published': '2026-11-18T09:00:00+05:30',
            'raw_content': 'Experience with Kubernetes is required.',
            'extracted_data': {'role': 'Platform Engineer'},
          },
        ],
      });
      final otherThread = BlogThread.fromJson({
        'id': 43,
        'company_slug': 'other-corp',
        'posts': [
          {
            'id': 'other',
            'published': '2026-11-17T09:00:00+05:30',
            'raw_content': 'Experience with another platform.',
          },
        ],
      });
      final nonmatchingCompanySegment = BlogThread.fromJson({
        'id': 42,
        'company_slug': 'example-corp',
        'posts': [
          {'id': 'different-year-post'},
        ],
      });

      expect(
        apiBlogPostMatchesQuery(matchingThread.posts.first, 'kubernetes'),
        isTrue,
      );
      expect(
        apiBlogPostMatchesQuery(matchingThread.posts.first, 'Platform'),
        isTrue,
      );
      expect(
        apiBlogPostMatchesQuery(matchingThread.posts.first, 'AI'),
        isFalse,
      );
      expect(
        filterBlogThreadsByPostQuery(
          [matchingThread, otherThread],
          'kubernetes',
        ).map((thread) => thread.id),
        [42],
      );
      expect(
        filterBlogThreadsByMatchedPostIds(
          [matchingThread, otherThread, nonmatchingCompanySegment],
          {
            'example-corp': {'match'},
          },
        ).map((thread) => thread.id),
        [42],
      );
    });
  });
}

import 'package:InstiApp/src/api/apiclient.dart';
import 'package:InstiApp/src/api/chatbotapiclient.dart';
import 'package:InstiApp/src/api/model/blog_api.dart';
import 'package:InstiApp/src/api/model/user.dart';
import 'package:InstiApp/src/blocs/blog_bloc.dart';
import 'package:InstiApp/src/blocs/ia_bloc.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Serves placement posts "post-0", "post-1", ... in pages of 20, and fails
/// past the last page like the paginated backend does.
class _FakeApi implements InstiAppApi {
  _FakeApi(this.totalPosts);

  final int totalPosts;
  final requestedPages = <int>[];

  @override
  Future<BlogPostsPage> getPlacementBlogPosts(
      String sessionId, Map<String, dynamic> query) async {
    final page = query['page'] as int;
    requestedPages.add(page);
    final start = (page - 1) * 20;
    if (start >= totalPosts && page > 1) throw Exception('404 Invalid page');
    final end = (start + 20).clamp(0, totalPosts);
    return BlogPostsPage.fromJson({
      'results': [
        for (var i = start; i < end; i++)
          {
            'id': 'post-$i',
            'raw_company_name': 'Company $i',
            'published': '2026-10-01T10:00:00Z',
            'raw_content': 'Content $i',
            'link': 'https://example.com/$i',
          },
      ],
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeInstiAppBloc implements InstiAppBloc {
  _FakeInstiAppBloc(this.client);

  @override
  final InstiAppApi client;

  @override
  final ChatBotApi clientChatBot = ChatBotApi(Dio());

  @override
  Session? currSession;

  @override
  String getSessionIdHeader() => 'sessionid=test';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('PostBloc.loadPostById (blog notification target)', () {
    test('loads pages until the notified post is in the blog list', () async {
      final api = _FakeApi(60);
      final postBloc =
          PostBloc(_FakeInstiAppBloc(api), postType: PostType.Placement);

      await postBloc.loadPostById('post-45');

      expect(api.requestedPages, [1, 2, 3]);
      expect(postBloc.blog.value.map((post) => post.id), contains('post-45'));
    });

    test('stops quietly when the post is not found before the last page',
        () async {
      final api = _FakeApi(40);
      final postBloc =
          PostBloc(_FakeInstiAppBloc(api), postType: PostType.Placement);

      await postBloc.loadPostById('missing-post');

      expect(api.requestedPages, [1, 2, 3]);
      expect(postBloc.blog.value.length, 40);
    });
  });
}

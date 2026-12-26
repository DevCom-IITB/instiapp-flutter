import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:InstiApp/src/api/apiclient.dart';
import 'package:InstiApp/src/api/model/mess_menu_last_updated.dart';

void main() {
  group('mess menu last-updated response', () {
    test('parses the API timestamp and status', () {
      final response = MessMenuLastUpdated.fromJson({
        'hostel': 'H19',
        'last_updated': '2026-06-08T21:39:19.802000',
        'success': true,
      });

      expect(response.hostel, 'H19');
      expect(response.lastUpdated, DateTime(2026, 6, 8, 21, 39, 19, 802));
      expect(response.success, isTrue);
    });

    test('rejects a response without a timestamp', () {
      expect(
        () => MessMenuLastUpdated.fromJson({
          'hostel': 'H19',
          'success': true,
        }),
        throwsFormatException,
      );
    });

    test('formats hostel identifiers for the endpoint', () {
      expect(messMenuLastUpdatedHostelCode('19'), 'H19');
      expect(messMenuLastUpdatedHostelCode('H-19'), 'H19');
      expect(messMenuLastUpdatedHostelCode('tansa'), 'tansa');
    });

    test('sends last-updated requests to the configured API host', () async {
      Uri? requestedUri;
      final dio = Dio(BaseOptions(baseUrl: messMenuLastUpdatedApiBaseUrl))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              requestedUri = options.uri;
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'hostel': 'H19',
                    'last_updated': '2026-06-08T21:39:19.802000',
                    'success': true,
                  },
                ),
              );
            },
          ),
        );

      await InstiAppApi(
        dio,
        baseUrl: messMenuLastUpdatedApiBaseUrl,
      ).getMessMenuLastUpdated('H19');

      expect(
        requestedUri,
        Uri.parse(
          '${messMenuLastUpdatedApiBaseUrl}menu-last-updated/H19',
        ),
      );
    });
  });
}

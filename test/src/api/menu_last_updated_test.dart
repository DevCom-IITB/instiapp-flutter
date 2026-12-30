import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:InstiApp/src/api/apiclient.dart';
import 'package:InstiApp/src/api/model/mess_menu_last_updated.dart';

void main() {
  group('mess menu last-updated response', () {
    test('parses the API timestamp and status', () {
      final response = MessMenuLastUpdated.fromJson({
        'hostel': 'H19',
        'last_updated': '2026-08-24T18:46:12.888000Z',
        'success': true,
      });

      expect(response.hostel, 'H19');
      expect(response.lastUpdated, DateTime.utc(2026, 8, 24, 18, 46, 12, 888));
      expect(response.lastUpdated.isUtc, isTrue);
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

    test('uses the same API base for menus and last-updated dates', () async {
      final requestedUris = <Uri>[];
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              requestedUris.add(options.uri);
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: options.uri.path.endsWith('/mess')
                      ? <Map<String, dynamic>>[]
                      : {
                          'hostel': 'H19',
                          'last_updated': '2026-08-24T18:46:12.888000Z',
                          'success': true,
                        },
                ),
              );
            },
          ),
        );

      final client = InstiAppApi(dio);
      await client.getHostelMess();
      await client.getMessMenuLastUpdated('H19');

      expect(
        requestedUris.map((uri) => uri.toString()),
        [
          'https://gymkhana.iitb.ac.in/instiapp/api/mess',
          'https://gymkhana.iitb.ac.in/instiapp/api/menu-last-updated/H19',
        ],
      );
    });
  });
}

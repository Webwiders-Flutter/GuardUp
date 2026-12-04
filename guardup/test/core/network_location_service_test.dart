import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/services/location/network_location.service.dart';

/// Answers every request with [respond] and records it.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.respond);

  final ResponseBody Function(RequestOptions options) respond;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(String body, int status) => ResponseBody.fromString(
  body,
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

void main() {
  test('reads lat/lng/accuracy from the Google Geolocation API', () async {
    final adapter = _FakeAdapter(
      (_) =>
          _json('{"location":{"lat":28.61,"lng":77.2},"accuracy":1500.0}', 200),
    );
    final service = NetworkLocationService(
      dio: Dio()..httpClientAdapter = adapter,
      apiKey: 'key',
    );

    final fix = await service.locate();
    expect(fix?.latitude, 28.61);
    expect(fix?.longitude, 77.2);
    expect(fix?.accuracy, 1500);

    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.queryParameters['key'], 'key');
    expect(request.data, {'considerIp': true});
  });

  test('returns null instead of throwing when the API fails', () async {
    final service = NetworkLocationService(
      dio: Dio()
        ..httpClientAdapter = _FakeAdapter(
          (_) => _json('{"error":{"code":403}}', 403),
        ),
      apiKey: 'key',
    );

    expect(await service.locate(), isNull);
  });

  test('skips the request without an API key', () async {
    final adapter = _FakeAdapter((_) => _json('{}', 200));
    final service = NetworkLocationService(
      dio: Dio()..httpClientAdapter = adapter,
      apiKey: '',
    );

    expect(await service.locate(), isNull);
    expect(adapter.requests, isEmpty);
  });
}

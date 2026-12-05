import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora_ai_app/core/constants/api_constants.dart';
import 'package:nexora_ai_app/core/network/auth_interceptor.dart';
import 'package:nexora_ai_app/core/security/secure_storage_service.dart';

class _Storage extends Fake implements SecureStorageService {
  int byokReads = 0;

  @override
  Future<String?> getAccessToken() async => 'session';

  @override
  Future<String?> getCsrfToken() async => 'csrf';

  @override
  Future<Map<String, String?>> getByokChat() async {
    byokReads++;
    return {
      'key': 'test-key',
      'provider': 'test-provider',
      'model': 'test-model'
    };
  }
}

void main() {
  test('only the chat stream reads and attaches custom model credentials',
      () async {
    final storage = _Storage();
    final dio = Dio();
    final refreshDio = Dio();
    addTearDown(dio.close);
    addTearDown(refreshDio.close);
    dio.interceptors.addAll([
      AuthInterceptor(storage, refreshDio),
      InterceptorsWrapper(onRequest: (options, handler) {
        handler
            .resolve(Response<void>(requestOptions: options, statusCode: 200));
      }),
    ]);

    final history = await dio.get<void>(ApiConstants.conversations);
    expect(storage.byokReads, 0);
    expect(history.requestOptions.headers['Authorization'], 'Bearer session');
    expect(history.requestOptions.headers['X-CSRF-Token'], 'csrf');
    expect(history.requestOptions.headers.containsKey('x-custom-chat-key'),
        isFalse);

    final chat = await dio.post<void>(ApiConstants.chatStream);
    expect(storage.byokReads, 1);
    expect(chat.requestOptions.headers,
        containsPair('x-custom-chat-key', 'test-key'));
    expect(chat.requestOptions.headers,
        containsPair('x-custom-chat-provider', 'test-provider'));
    expect(chat.requestOptions.headers,
        containsPair('x-custom-chat-model', 'test-model'));
  });
}

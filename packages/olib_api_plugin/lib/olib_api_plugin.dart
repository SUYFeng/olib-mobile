import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'src/models.dart';
export 'src/models.dart';

typedef _Json = Map<String, dynamic>;

class DownloadLimitReachedException implements Exception {
  @override
  String toString() => 'Daily download limit reached';
}

class _Failure implements Exception {
  final String reason;
  const _Failure(this.reason);
}

class ZLibraryApi {
  final Dio _http = Dio(
    BaseOptions(
      responseType: ResponseType.plain,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 25),
      followRedirects: false,
      validateStatus: (code) => code != null,
    ),
  );
  Uri _base = Uri.https('bookroom.lifestyle');
  User? _session;
  int _generation = 0;
  ZLibraryApi();
  ZLibraryApi.inMemory(HttpClientAdapter adapter) {
    _http.httpClientAdapter = adapter;
    _base = Uri.https('example.invalid');
  }
  void close() => _http.close(force: true);
  bool get isLoggedIn => _session != null;
  void clearSession() {
    _generation++;
    _session = null;
  }

  static Uri _origin(String name) {
    final host = name
        .trim()
        .replaceFirst(RegExp(r'^https://'), '')
        .replaceFirst(RegExp(r'/$'), '');
    if (!RegExp(r'^[a-zA-Z0-9.-]+(:[0-9]+)?$').hasMatch(host)) {
      throw const FormatException('Invalid domain');
    }
    return Uri.https(host);
  }

  void setDomain(String domain) {
    final origin = _origin(domain);
    if (_base != origin) {
      clearSession();
      _base = origin;
    }
  }

  static Future<int?> probeDomain(
    String domain, {
    HttpClientAdapter? adapter,
  }) async {
    final api = adapter == null ? ZLibraryApi() : ZLibraryApi.inMemory(adapter);
    final timer = Stopwatch()..start();
    try {
      api.setDomain(domain);
      await api._request('/eapi/info/ok').timeout(const Duration(seconds: 6));
      return timer.elapsedMilliseconds;
    } catch (_) {
      return null;
    } finally {
      api.close();
    }
  }

  static bool _validToken(String id, String key) =>
      RegExp(r'^[0-9]+$').hasMatch(id) &&
      RegExp(r'^[a-zA-Z0-9._~+/=-]+$').hasMatch(key);

  Future<_Json> _request(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    User? credentials,
    CancelToken? cancelToken,
    bool comments = false,
  }) async {
    final auth = credentials ?? _session;
    final r = await _http.request<String>(
      _base.resolve(path).toString(),
      queryParameters: query,
      data: body,
      cancelToken: cancelToken,
      options: Options(
        method: body == null ? 'GET' : 'POST',
        contentType: body is String ? Headers.formUrlEncodedContentType : null,
        headers: {
          'Accept': 'application/json',
          'source': 'android',
          if (auth != null)
            'Cookie':
                'remix_userid=${auth.id}; remix_userkey=${auth.remixUserkey}',
        },
      ),
    );
    if (r.statusCode == 403) throw const _Failure('cf_blocked');
    if (r.statusCode == 401) throw const _Failure('unauthorized');
    if (r.statusCode != 200) throw const _Failure('line_error');
    final json = jsonDecode(r.data ?? '');
    if (json is! _Json) throw const _Failure('protocol_error');
    if (comments) return json;
    if (json['success'] == 0) {
      final error = (json['error'] ?? json['message'] ?? 'Request failed')
          .toString();
      throw _Failure(error);
    }
    if (json['success'] != 1) throw const _Failure('protocol_error');
    return json;
  }

  Future<ApiResponse<T>> _guard<T>(Future<ApiResponse<T>> Function() fn) async {
    try {
      return await fn();
    } on _Failure catch (e) {
      return ApiResponse.failure(e.reason);
    } on DioException {
      return ApiResponse.failure('network_error');
    } on FormatException {
      return ApiResponse.failure('protocol_error');
    } on TypeError {
      return ApiResponse.failure('protocol_error');
    }
  }

  Future<ApiResponse<User>> _authenticate({FormData? login, User? token}) {
    final version = _generation;
    return _guard(() async {
      if (token != null && !_validToken(token.id, token.remixUserkey))
        throw const _Failure('protocol_error');
      final json = await _request(
        login != null ? '/eapi/user/login' : '/eapi/user/profile',
        body: login,
        credentials: token,
      );
      final raw = json['user'];
      if (raw is! _Json) throw const _Failure('protocol_error');
      final user = User.fromJson({
        if (token != null) 'remix_userkey': token.remixUserkey,
        ...raw,
      });
      if (!_validToken(user.id, user.remixUserkey) ||
          (token != null && user.id != token.id)) {
        throw const _Failure('protocol_error');
      }
      if (version != _generation) throw const _Failure('line_error');
      _session = user;
      return ApiResponse.success(user);
    });
  }

  Future<ApiResponse<User>> login(String email, String password) {
    clearSession();
    return _authenticate(
      login: FormData.fromMap({'email': email, 'password': password}),
    );
  }

  Future<ApiResponse<User>> loginWithToken(String userId, String userKey) {
    clearSession();
    return _authenticate(
      token: User(id: userId, name: '', email: '', remixUserkey: userKey),
    );
  }

  Future<ApiResponse<User>> getProfile() async {
    final current = _session;
    if (current == null) return ApiResponse.failure('Not logged in');
    return _authenticate(token: current);
  }

  Future<ApiResponse<List<Book>>> _books(
    String path, {
    String? form,
    _Json? query,
  }) => _guard(() async {
    final data = await _request(path, body: form, query: query);
    final items = data['books'] ?? data['similar'];
    if (items is! List) throw const _Failure('protocol_error');
    final meta = data['pagination'] ?? data['meta'];
    final books = <Book>[];
    for (final item in items) {
      if (item is! _Json) continue;
      final raw = item['book'] is _Json ? item['book'] as _Json : item;
      if (int.tryParse('${raw['id']}') == null) continue;
      books.add(Book.fromJson(raw));
    }
    if (items.isNotEmpty && books.isEmpty)
      throw const _Failure('protocol_error');
    return ApiResponse.success(
      books,
      meta: meta is _Json ? meta : {'total_pages': data['total_pages'] ?? 1},
    );
  });

  Future<ApiResponse<List<Book>>> search({
    String? message,
    int? yearFrom,
    int? yearTo,
    List<String>? languages,
    List<String>? extensions,
    String? order,
    int? page,
    int? limit,
    bool? exact,
  }) {
    final form = Uri(
      queryParameters: <String, dynamic>{
        'message': message ?? '',
        'page': '${page ?? 1}',
        'limit': '${limit ?? 20}',
        if (yearFrom != null) 'yearFrom': '$yearFrom',
        if (yearTo != null) 'yearTo': '$yearTo',
        if (exact == true) 'e': '1',
        if (order != null && order.isNotEmpty) 'order': order,
        if (languages != null) 'languages[]': languages,
        if (extensions != null)
          'extensions[]': extensions.map((s) => s.toUpperCase()).toList(),
      },
    ).query;
    return _books('/eapi/book/search', form: form);
  }

  Future<ApiResponse<List<Book>>> getMostPopular() =>
      _books('/eapi/book/most-popular');
  Future<ApiResponse<List<Book>>> getRecently() =>
      _books('/eapi/book/recently');
  Future<ApiResponse<List<Book>>> getUserRecommended() =>
      _books('/eapi/user/book/recommended');
  Future<ApiResponse<List<Book>>> getUserSaved({
    String? order,
    int? page,
    int? limit,
  }) => _books(
    '/eapi/user/book/saved',
    query: {
      if (order != null) 'order': order,
      'page': page ?? 1,
      'limit': limit ?? 50,
    },
  );
  Future<ApiResponse<List<Book>>> getUserDownloaded({
    String? order,
    int? page,
    int? limit,
  }) => _books(
    '/eapi/user/book/downloaded',
    query: {
      if (order != null) 'order': order,
      'page': page ?? 1,
      'limit': limit ?? 50,
    },
  );

  String _book(String id, String hash) =>
      '/eapi/book/${Uri.encodeComponent(id)}/${Uri.encodeComponent(hash)}';
  Future<ApiResponse<List<Book>>> similar(String bookId, String hashId) =>
      _books('${_book(bookId, hashId)}/similar');
  Future<ApiResponse<Book>> getBookInfo(String bookId, String hashId) =>
      _guard(() async {
        final result = await _request(_book(bookId, hashId));
        return ApiResponse.success(Book.fromJson(result['book'] as _Json));
      });
  Future<ApiResponse<void>> _save(String id, String action) =>
      _guard<void>(() async {
        await _request(
          '/eapi/user/book/${Uri.encodeComponent(id)}/$action',
          body: '',
        );
        return const ApiResponse<void>(success: true);
      });
  Future<ApiResponse<void>> saveBook(String bookId) => _save(bookId, 'save');
  Future<ApiResponse<void>> unsaveUserBook(String bookId) =>
      _save(bookId, 'unsave');
  Future<_Json> getBookComments(String bookId) => _request(
    '/papi/comments/book/${Uri.encodeComponent(bookId)}',
    comments: true,
  );

  Future<void> downloadBook(
    String id,
    String hash,
    String path, {
    ProgressCallback? onProgress,
    CancelToken? cancelToken,
  }) async {
    final origin = _base;
    final generation = _generation;
    if (!isLoggedIn) throw StateError('Not logged in');
    late final _Json result;
    try {
      result = await _request(
        '${_book(id, hash)}/file',
        cancelToken: cancelToken,
      );
    } on _Failure catch (e) {
      if (RegExp(r'limit|quota', caseSensitive: false).hasMatch(e.reason)) {
        throw DownloadLimitReachedException();
      }
      throw StateError('Download request failed');
    }
    final file = result['file'];
    final link =
        (file is _Json ? file['downloadLink'] : null) ??
        result['downloadLink'] ??
        result['url'] ??
        result['link'];
    if (link is! String || link.isEmpty)
      throw const FormatException('Missing download link');
    var target = origin.resolve(link);
    // Signed file links and redirect targets never receive account headers.
    for (var hop = 0; hop <= 5; hop++) {
      if (generation != _generation ||
          target.scheme != 'https' ||
          target.host.isEmpty ||
          target.userInfo.isNotEmpty)
        throw StateError('Invalid download target');
      final response = await _http.getUri<ResponseBody>(
        target,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: const Duration(seconds: 60),
        ),
        cancelToken: cancelToken,
      );
      final data = response.data!;
      final type =
          response.headers.value(Headers.contentTypeHeader)?.toLowerCase() ??
          '';
      final location = response.headers.value('location');
      if ([301, 302, 303, 307, 308].contains(response.statusCode) &&
          location != null) {
        await data.stream.listen(null).cancel();
        target = target.resolve(location);
        continue;
      }
      if (response.statusCode != 200 ||
          type.contains('text/html') ||
          type.contains('application/json')) {
        await data.stream.listen(null).cancel();
        throw StateError('Invalid download response');
      }
      final total =
          int.tryParse(
            response.headers.value(Headers.contentLengthHeader) ?? '',
          ) ??
          -1;
      var count = 0;
      final sink = File(path).openWrite();
      try {
        await sink.addStream(
          data.stream.map((chunk) {
            if (cancelToken?.isCancelled == true)
              throw cancelToken!.cancelError!;
            if (generation != _generation) throw StateError('Session changed');
            count += chunk.length;
            onProgress?.call(count, total);
            return chunk;
          }),
        );
      } finally {
        await sink.close();
      }
      if (count == 0 ||
          (total >= 0 &&
              total != count &&
              response.headers.value('content-encoding') == null)) {
        throw const FormatException('Incomplete download');
      }
      return;
    }
    throw StateError('Too many download redirects');
  }
}

import 'dart:convert';

import 'package:dio/dio.dart';

import '../../models/ask.dart';
import '../../models/collection.dart';
import '../../models/note.dart';
import '../../models/paginated_response.dart';
import '../../models/profile.dart';
import '../../models/read_later.dart';
import '../../models/saved_url.dart';
import '../../models/user_me.dart';
import '../auth/hazy_auth.dart';
import '../config/app_config.dart';
import 'api_exception.dart';

/// Thin wrapper over `/v1/**` (see `docs/hazy-info.md`). Every method returns
/// decoded models or throws [ApiException] — never a raw [DioException] — per
/// the `{ data }` / `{ error }` envelope contract.
class ApiClient {
  ApiClient({
    required Future<String?> Function() getToken,
    String? Function()? getProfileId,
    void Function(bool isOnline)? onConnectivityChanged,
  })  : _getToken = getToken,
        _getProfileId = getProfileId,
        _onConnectivityChanged = onConnectivityChanged,
        _dio = Dio(
          BaseOptions(
            baseUrl: AppConfig.normalizedApiBaseUrl,
            connectTimeout: const Duration(seconds: 10),
            // POST /items fetches metadata server-side with an ~8s budget.
            receiveTimeout: const Duration(seconds: 15),
          ),
        ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final isPublicConnectToken = options.path == '/connect/token';
          if (!isPublicConnectToken) {
            final token = await _getToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          final profileId = _getProfileId?.call();
          if (profileId != null && profileId.isNotEmpty) {
            options.headers['X-Hazy-Profile-Id'] = profileId;
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          _onConnectivityChanged?.call(true);
          handler.next(response);
        },
        onError: (error, handler) {
          if (error.response != null) {
            // Reached the server even though it returned an HTTP error status.
            _onConnectivityChanged?.call(true);
          } else if (error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.sendTimeout ||
              error.type == DioExceptionType.receiveTimeout ||
              error.type == DioExceptionType.unknown) {
            _onConnectivityChanged?.call(false);
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio _dio;
  final Future<String?> Function() _getToken;
  final String? Function()? _getProfileId;
  final void Function(bool isOnline)? _onConnectivityChanged;

  Future<Map<String, dynamic>> _unwrap(Future<Response> request) async {
    late final Response response;
    try {
      response = await request;
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map<String, dynamic> && data['error'] is Map) {
        throw _errorFrom(data, e.response?.statusCode);
      }
      throw ApiException.network(e.message ?? 'Network request failed');
    }

    final data = response.data;
    if (data is Map<String, dynamic>) {
      if (data['error'] is Map) {
        throw _errorFrom(data, response.statusCode);
      }
      if (data.containsKey('data')) {
        return data['data'] as Map<String, dynamic>;
      }
    }
    throw ApiException.network('Malformed response from server');
  }

  ApiException _errorFrom(Map<String, dynamic> data, int? status) {
    final error = data['error'] as Map<String, dynamic>;
    return ApiException(
      code: error['code'] as String? ?? 'internal_error',
      message: error['message'] as String? ?? 'Something went wrong.',
      details: (error['details'] as Map<String, dynamic>?),
      httpStatus: status,
    );
  }

  // ---- Connect with Hazy (PKCE S256) --------------------------------

  /// Public endpoint that exchanges a one-time authorization code for an
  /// `hz_...` connected-app bearer token.
  Future<ConnectTokenResult> exchangeConnectCode({
    required String code,
    required String codeVerifier,
    required String redirectUri,
  }) async {
    final json = await _unwrap(
      _dio.post(
        '/connect/token',
        data: {
          'code': code,
          'codeVerifier': codeVerifier,
          'redirectUri': redirectUri,
        },
      ),
    );
    return ConnectTokenResult.fromJson(json);
  }

  // ---- Profiles -----------------------------------------------------

  Future<List<HazyProfile>> listProfiles() async {
    final response = await _dio.get('/profiles');
    final data = response.data;
    if (data is Map<String, dynamic>) {
      if (data['error'] is Map) {
        throw _errorFrom(data, response.statusCode);
      }
      final payload = data['data'];
      if (payload is List<dynamic>) {
        return payload
            .whereType<Map<String, dynamic>>()
            .map(HazyProfile.fromJson)
            .where((p) => p.id.isNotEmpty)
            .toList();
      }
      if (payload is Map<String, dynamic>) {
        final rawList = payload['profiles'] ?? payload['items'];
        if (rawList is List<dynamic>) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map(HazyProfile.fromJson)
              .where((p) => p.id.isNotEmpty)
              .toList();
        }
      }
    }
    throw ApiException.network('Malformed profiles response from server');
  }

  Future<HazyProfile> createProfile(String name) async {
    final json = await _unwrap(_dio.post('/profiles', data: {'name': name}));
    final profileJson =
        json['profile'] is Map<String, dynamic> ? json['profile'] as Map<String, dynamic> : json;
    return HazyProfile.fromJson(profileJson);
  }

  Future<HazyProfile> updateProfile(String id, String name) async {
    final json = await _unwrap(
      _dio.patch('/profiles/$id', data: {'name': name}),
    );
    final profileJson =
        json['profile'] is Map<String, dynamic> ? json['profile'] as Map<String, dynamic> : json;
    return HazyProfile.fromJson(profileJson);
  }

  Future<void> deleteProfile(String id) => _unwrap(_dio.delete('/profiles/$id'));

  // ---- Saved items --------------------------------------------------

  Future<SavedUrl> saveUrl(String url) async {
    final json = await _unwrap(_dio.post('/items', data: {'url': url}));
    return SavedUrl.fromJson(json);
  }

  Future<PaginatedResponse<SavedUrl>> listItems({
    String? cursor,
    int limit = 30,
    String sort = 'newest',
  }) async {
    final json = await _unwrap(
      _dio.get(
        '/items',
        queryParameters: {
          if (cursor != null) 'cursor': cursor,
          'limit': limit,
          'sort': sort,
        },
      ),
    );
    return PaginatedResponse.fromJson(json, SavedUrl.fromJson);
  }

  Future<SavedUrl> getItem(String id) async {
    final json = await _unwrap(_dio.get('/items/$id'));
    return SavedUrl.fromJson(json);
  }

  Future<SavedUrl> updateItem(
    String id, {
    String? title,
    String? domain,
    String? summary,
    String? ogImageUrl,
    List<String>? tags,
  }) async {
    final json = await _unwrap(
      _dio.patch(
        '/items/$id',
        data: {
          if (title != null) 'title': title,
          if (domain != null) 'domain': domain,
          if (summary != null) 'summary': summary,
          if (ogImageUrl != null) 'ogImageUrl': ogImageUrl,
          if (tags != null) 'tags': tags,
        },
      ),
    );
    return SavedUrl.fromJson(json);
  }

  Future<List<String>> updateItemProfiles(
    String id,
    List<String> profileIds,
  ) async {
    final json = await _unwrap(
      _dio.patch('/items/$id/profiles', data: {'profileIds': profileIds}),
    );
    return (json['profileIds'] as List<dynamic>? ?? const []).cast<String>();
  }

  Future<void> deleteItem(String id) => _unwrap(_dio.delete('/items/$id'));

  Future<SavedUrl> refetchItem(String id) async {
    final json = await _unwrap(_dio.post('/items/$id/refetch'));
    return SavedUrl.fromJson(json);
  }

  Future<SavedUrl> summarizeItem(String id) async {
    final json = await _unwrap(_dio.post('/items/$id/summarize'));
    return SavedUrl.fromJson(json);
  }

  /// Downloads the item's preview image as raw bytes — unlike every other
  /// call, this endpoint streams the image binary directly rather than the
  /// `{ data }` JSON envelope, so it bypasses [_unwrap].
  Future<List<int>> downloadItemImage(String id) async {
    try {
      final response = await _dio.get<List<int>>(
        '/items/$id/image',
        options: Options(responseType: ResponseType.bytes),
      );
      return response.data!;
    } on DioException catch (e) {
      final data = e.response?.data;
      Map<String, dynamic>? envelope;
      if (data is Map<String, dynamic>) {
        envelope = data;
      } else if (data is List<int>) {
        try {
          final decoded = jsonDecode(utf8.decode(data));
          if (decoded is Map<String, dynamic>) envelope = decoded;
        } catch (_) {
          // Error body wasn't JSON — fall through to the network exception.
        }
      }
      if (envelope != null && envelope['error'] is Map) {
        throw _errorFrom(envelope, e.response?.statusCode);
      }
      throw ApiException.network(e.message ?? 'Network request failed');
    }
  }

  // ---- Search ---------------------------------------------------------

  Future<List<SavedUrl>> search(String query, {int limit = 20}) async {
    final json = await _unwrap(
      _dio.get(
        '/search',
        queryParameters: {'q': query, 'limit': limit},
      ),
    );
    return (json['items'] as List<dynamic>)
        .map((e) => SavedUrl.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ---- Read later -------------------------------------------------------

  Future<ReadLaterQueue> getReadLaterQueue() async {
    final json = await _unwrap(_dio.get('/read-later'));
    return ReadLaterQueue.fromJson(json);
  }

  Future<void> updateReadLaterStatus(
    String itemId, {
    required ReadLaterStatus status,
    DateTime? snoozedUntil,
  }) {
    return _unwrap(
      _dio.patch(
        '/read-later/$itemId',
        data: {
          'status': status.toJson(),
          if (snoozedUntil != null)
            'snoozedUntil': snoozedUntil.toUtc().toIso8601String(),
        },
      ),
    );
  }

  Future<ReadLaterStats> getReadLaterStats() async {
    final json = await _unwrap(_dio.get('/read-later/stats'));
    return ReadLaterStats.fromJson(json);
  }

  // ---- Collections --------------------------------------------------

  Future<List<Collection>> listCollections() async {
    final json = await _unwrap(_dio.get('/collections'));
    return (json['items'] as List<dynamic>)
        .map((e) => Collection.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Collection> createCollection({
    required String name,
    String? description,
    String? color,
  }) async {
    final json = await _unwrap(
      _dio.post(
        '/collections',
        data: {
          'name': name,
          if (description != null) 'description': description,
          if (color != null) 'color': color,
        },
      ),
    );
    return Collection.fromJson(json);
  }

  Future<CollectionDetail> getCollection(String id) async {
    final json = await _unwrap(_dio.get('/collections/$id'));
    return CollectionDetail.fromJson(json);
  }

  Future<void> updateCollection(
    String id, {
    String? name,
    String? description,
    String? color,
  }) {
    return _unwrap(
      _dio.patch(
        '/collections/$id',
        data: {
          if (name != null) 'name': name,
          if (description != null) 'description': description,
          if (color != null) 'color': color,
        },
      ),
    );
  }

  Future<void> deleteCollection(String id) =>
      _unwrap(_dio.delete('/collections/$id'));

  Future<List<String>> updateCollectionProfiles(
    String id,
    List<String> profileIds,
  ) async {
    final json = await _unwrap(
      _dio.patch('/collections/$id/profiles', data: {'profileIds': profileIds}),
    );
    return (json['profileIds'] as List<dynamic>? ?? const []).cast<String>();
  }

  /// Summarizes every item in the collection into one AI overview.
  /// `locale` is `"en"` | `"ja"`; omit to let the server infer it.
  /// Also persisted server-side (`Collection.summary`/`summaryUpdatedAt`).
  Future<CollectionSummary> summarizeCollection(
    String id, {
    String? locale,
  }) async {
    final json = await _unwrap(
      _dio.post(
        '/collections/$id/summarize',
        data: {if (locale != null) 'locale': locale},
      ),
    );
    return CollectionSummary.fromJson(json);
  }

  Future<void> addItemToCollection(String collectionId, String savedUrlId) {
    return _unwrap(
      _dio.post(
        '/collections/$collectionId/items',
        data: {'savedUrlId': savedUrlId},
      ),
    );
  }

  Future<void> removeItemFromCollection(
    String collectionId,
    String savedUrlId,
  ) {
    return _unwrap(
      _dio.delete('/collections/$collectionId/items/$savedUrlId'),
    );
  }

  // ---- Ask ------------------------------------------------------------

  Future<AskResponse> askQuestion(
    String question, {
    String? answerLanguageOverride,
    List<String>? collectionIds,
  }) async {
    final json = await _unwrap(
      _dio.post(
        '/ask',
        data: {
          'question': question,
          if (answerLanguageOverride != null)
            'answerLanguageOverride': answerLanguageOverride,
          if (collectionIds != null && collectionIds.isNotEmpty)
            'collectionIds': collectionIds,
        },
      ),
    );
    return AskResponse.fromJson(json);
  }

  Future<List<AskThread>> listAskThreads() async {
    final json = await _unwrap(_dio.get('/ask/threads'));
    return (json['items'] as List<dynamic>)
        .map((e) => AskThread.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AskThreadWithMessages> getAskThread(String id) async {
    final json = await _unwrap(_dio.get('/ask/threads/$id'));
    return AskThreadWithMessages.fromJson(json);
  }

  Future<List<String>> updateAskThreadProfiles(
    String id,
    List<String> profileIds,
  ) async {
    final json = await _unwrap(
      _dio.patch('/ask/threads/$id/profiles', data: {'profileIds': profileIds}),
    );
    return (json['profileIds'] as List<dynamic>? ?? const []).cast<String>();
  }

  Future<void> deleteAskThread(String id) =>
      _unwrap(_dio.delete('/ask/threads/$id'));

  Future<AskResponse> askFollowUp(
    String threadId,
    String question, {
    String? answerLanguageOverride,
    List<String>? collectionIds,
  }) async {
    final json = await _unwrap(
      _dio.post(
        '/ask/threads/$threadId/messages',
        data: {
          'question': question,
          if (answerLanguageOverride != null)
            'answerLanguageOverride': answerLanguageOverride,
          if (collectionIds != null && collectionIds.isNotEmpty)
            'collectionIds': collectionIds,
        },
      ),
    );
    return AskResponse.fromJson(json);
  }

  // ---- Current user / preferences -------------------------------------

  Future<UserMe> getMe() async {
    final json = await _unwrap(_dio.get('/me'));
    return UserMe.fromJson(json);
  }

  Future<UserPreferences> updatePreferences({
    InterfaceLocale? interfaceLocale,
    AnswerLanguageMode? answerLanguageMode,
    bool? notifyReadLaterDigest,
    bool? notifyWeeklyStats,
  }) async {
    final json = await _unwrap(
      _dio.patch(
        '/me',
        data: {
          if (interfaceLocale != null)
            'interfaceLocale': interfaceLocale.toJson(),
          if (answerLanguageMode != null)
            'answerLanguageMode': answerLanguageMode.toJson(),
          if (notifyReadLaterDigest != null)
            'notifyReadLaterDigest': notifyReadLaterDigest,
          if (notifyWeeklyStats != null)
            'notifyWeeklyStats': notifyWeeklyStats,
        },
      ),
    );
    return UserPreferences.fromJson(json);
  }

  // ---- Export (raw text / JSON) ---------------------------------------

  Future<String> _getRawText(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<String>(
        path,
        queryParameters: queryParameters,
        options: Options(responseType: ResponseType.plain),
      );
      return response.data ?? '';
    } on DioException catch (e) {
      final data = e.response?.data;
      Map<String, dynamic>? envelope;
      if (data is Map<String, dynamic>) {
        envelope = data;
      } else if (data is String && data.trim().startsWith('{')) {
        try {
          final decoded = jsonDecode(data);
          if (decoded is Map<String, dynamic>) envelope = decoded;
        } catch (_) {
          // Fall through to network error.
        }
      }
      if (envelope != null && envelope['error'] is Map) {
        throw _errorFrom(envelope, e.response?.statusCode);
      }
      throw ApiException.network(e.message ?? 'Network request failed');
    }
  }

  /// Exports one item as Markdown (`md`) or JSON (`json`).
  Future<String> exportItem(
    String id, {
    String format = 'md',
    bool includeContent = true,
    bool includeNotes = true,
  }) {
    return _getRawText(
      '/export/items/$id',
      queryParameters: {
        'format': format,
        'includeContent': includeContent,
        'includeNotes': includeNotes,
      },
    );
  }

  /// Exports multiple items as Markdown (`md`) or JSON (`json`).
  Future<String> exportItems(
    List<String> ids, {
    String format = 'md',
    bool includeContent = true,
    bool includeNotes = true,
  }) {
    return _getRawText(
      '/export/items',
      queryParameters: {
        'ids': ids.join(','),
        'format': format,
        'includeContent': includeContent,
        'includeNotes': includeNotes,
      },
    );
  }

  /// Exports a collection as Markdown (`md`) or JSON (`json`).
  Future<String> exportCollection(
    String id, {
    String format = 'md',
    bool includeContent = true,
    bool includeNotes = true,
  }) {
    return _getRawText(
      '/export/collections/$id',
      queryParameters: {
        'format': format,
        'includeContent': includeContent,
        'includeNotes': includeNotes,
      },
    );
  }

  // ---- Hazy Note (`/v1/note/*`) ---------------------------------------

  Future<List<HazyNote>> listNotes() async {
    final response = await _dio.get('/note/notes');
    final data = response.data;
    if (data is Map<String, dynamic>) {
      if (data['error'] is Map) {
        throw _errorFrom(data, response.statusCode);
      }
      final payload = data['data'];
      if (payload is List<dynamic>) {
        return payload
            .whereType<Map<String, dynamic>>()
            .map(HazyNote.fromJson)
            .toList();
      }
      if (payload is Map<String, dynamic> && payload['items'] is List<dynamic>) {
        return (payload['items'] as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(HazyNote.fromJson)
            .toList();
      }
    }
    throw ApiException.network('Malformed response from server');
  }

  Future<HazyNote> getNote(String id) async {
    final json = await _unwrap(_dio.get('/note/notes/$id'));
    return HazyNote.fromJson(json);
  }

  Future<HazyNote> createNote({
    required String title,
    required List<NoteDeltaOp> body,
    NoteStatus status = NoteStatus.draft,
    String? projectId,
    List<NoteTag>? tags,
  }) async {
    final json = await _unwrap(
      _dio.post(
        '/note/notes',
        data: {
          'title': title,
          'body': body.map((op) => op.toJson()).toList(),
          'status': status.toJson(),
          if (projectId != null) 'projectId': projectId,
          if (tags != null) 'tags': tags.map((t) => t.toJson()).toList(),
        },
      ),
    );
    return HazyNote.fromJson(json);
  }

  Future<HazyNote> updateNote(
    String id, {
    String? title,
    List<NoteDeltaOp>? body,
    NoteStatus? status,
    List<NoteTag>? tags,
  }) async {
    final json = await _unwrap(
      _dio.patch(
        '/note/notes/$id',
        data: {
          if (title != null) 'title': title,
          if (body != null) 'body': body.map((op) => op.toJson()).toList(),
          if (status != null) 'status': status.toJson(),
          if (tags != null) 'tags': tags.map((t) => t.toJson()).toList(),
        },
      ),
    );
    return HazyNote.fromJson(json);
  }

  Future<void> deleteNote(String id) => _unwrap(_dio.delete('/note/notes/$id'));

  /// Generates an export draft for a note (`blog` | `memo` | `bullets`).
  Future<NoteExportDraft> exportNoteDraft(
    String noteId, {
    String format = 'memo',
  }) async {
    final json = await _unwrap(
      _dio.get(
        '/note/export',
        queryParameters: {'noteId': noteId, 'format': format},
      ),
    );
    return NoteExportDraft.fromJson(json);
  }

  /// Exports a Hazy Note item/project for Gemini (`md` | `json`).
  Future<String> exportNoteForGemini({
    required String kind,
    required String id,
    String format = 'md',
    bool includeContent = true,
  }) {
    return _getRawText(
      '/note/export/gemini',
      queryParameters: {
        'kind': kind,
        'id': id,
        'format': format,
        'includeContent': includeContent,
      },
    );
  }
}

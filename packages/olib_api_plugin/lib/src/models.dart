// Field names follow the public models at 2164d9c in olib-mobile.
// This adapter accepts both numeric and string representations from the API.
int? _number(dynamic v) => v is int ? v : int.tryParse('$v');
bool? _flag(dynamic v) =>
    v == null ? null : v == true || v == 1 || v == '1' || v == 'true';

class Book {
  final int id;
  final String? contentType;
  final String title;
  final String? author;
  final String? volume;
  final int? year;
  final String? edition;
  final String? publisher;
  final String? identifier;
  final String? language;
  final int? pages;
  final String? series;
  final String? cover;
  final String? termsHash;
  final int? active;
  final int? deleted;
  final int? filesize;
  final String? filesizeString;
  final String? extension;
  final String? md5;
  final String? sha256;
  final String? href;
  final String? hash;
  final bool? kindleAvailable;
  final bool? sendToEmailAvailable;
  final String? interestScore;
  final String? qualityScore;
  final String? dl;
  final String? readOnlineUrl;
  final String? description;
  final bool? isUserSavedBook;
  final bool? readOnlineAvailable;
  const Book({
    required this.id,
    this.contentType,
    required this.title,
    this.author,
    this.volume,
    this.year,
    this.edition,
    this.publisher,
    this.identifier,
    this.language,
    this.pages,
    this.series,
    this.cover,
    this.termsHash,
    this.active,
    this.deleted,
    this.filesize,
    this.filesizeString,
    this.extension,
    this.md5,
    this.sha256,
    this.href,
    this.hash,
    this.kindleAvailable,
    this.sendToEmailAvailable,
    this.interestScore,
    this.qualityScore,
    this.dl,
    this.readOnlineUrl,
    this.description,
    this.isUserSavedBook,
    this.readOnlineAvailable,
  });
  factory Book.fromJson(Map<String, dynamic> j) => Book(
    id: _number(j['id']) ?? (throw const FormatException('Missing book id')),
    contentType: j['content_type']?.toString(),
    title: j['title']?.toString() ?? '',
    author: j['author']?.toString(),
    volume: j['volume']?.toString(),
    year: _number(j['year']),
    edition: j['edition']?.toString(),
    publisher: j['publisher']?.toString(),
    identifier: j['identifier']?.toString(),
    language: j['language']?.toString(),
    pages: _number(j['pages']),
    series: j['series']?.toString(),
    cover: j['cover']?.toString(),
    termsHash: j['terms_hash']?.toString(),
    active: _number(j['active']),
    deleted: _number(j['deleted']),
    filesize: _number(j['filesize']),
    filesizeString: j['filesizeString']?.toString(),
    extension: j['extension']?.toString(),
    md5: j['md5']?.toString(),
    sha256: j['sha256']?.toString(),
    href: j['href']?.toString(),
    hash: j['hash']?.toString(),
    kindleAvailable: _flag(j['kindleAvailable']),
    sendToEmailAvailable: _flag(j['sendToEmailAvailable']),
    interestScore: j['interestScore']?.toString(),
    qualityScore: j['qualityScore']?.toString(),
    dl: j['dl']?.toString(),
    readOnlineUrl: j['readOnlineUrl']?.toString(),
    description: j['description']?.toString(),
    isUserSavedBook: _flag((j['_isUserSavedBook'] ?? j['isUserSavedBook'])),
    readOnlineAvailable: _flag(j['readOnlineAvailable']),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'content_type': contentType,
    'title': title,
    'author': author,
    'volume': volume,
    'year': year,
    'edition': edition,
    'publisher': publisher,
    'identifier': identifier,
    'language': language,
    'pages': pages,
    'series': series,
    'cover': cover,
    'terms_hash': termsHash,
    'active': active,
    'deleted': deleted,
    'filesize': filesize,
    'filesizeString': filesizeString,
    'extension': extension,
    'md5': md5,
    'sha256': sha256,
    'href': href,
    'hash': hash,
    'kindleAvailable': kindleAvailable,
    'sendToEmailAvailable': sendToEmailAvailable,
    'interestScore': interestScore,
    'qualityScore': qualityScore,
    'dl': dl,
    'readOnlineUrl': readOnlineUrl,
    'description': description,
    '_isUserSavedBook': isUserSavedBook,
    'readOnlineAvailable': readOnlineAvailable,
  };
}

class User {
  final String id;
  final String name;
  final String email;
  final String? kindleEmail;
  final String remixUserkey;
  final int? downloadsLimit;
  final int? downloadsToday;
  final int? confirmed;
  final int? isPremium;
  const User({
    required this.id,
    required this.name,
    required this.email,
    this.kindleEmail,
    required this.remixUserkey,
    this.downloadsLimit,
    this.downloadsToday,
    this.confirmed,
    this.isPremium,
  });
  factory User.fromJson(Map<String, dynamic> j) => User(
    id: j['id']?.toString() ?? '',
    name: j['name']?.toString() ?? '',
    email: j['email']?.toString() ?? '',
    kindleEmail: j['kindle_email']?.toString(),
    remixUserkey: (j['remix_userkey'] ?? j['remix_user_key'])?.toString() ?? '',
    downloadsLimit: _number((j['downloads_limit'] ?? j['dailyDownloadLimit'])),
    downloadsToday: _number((j['downloads_today'] ?? j['dailyDownloadsCount'])),
    confirmed: _number(j['confirmed']),
    isPremium: _number(j['isPremium']),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'kindle_email': kindleEmail,
    'remix_userkey': remixUserkey,
    'downloads_limit': downloadsLimit,
    'downloads_today': downloadsToday,
    'confirmed': confirmed,
    'isPremium': isPremium,
  };
  int get downloadsLeft => (downloadsLimit ?? 10) - (downloadsToday ?? 0);
}

class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? message;
  final String? error;
  final Map<String, dynamic>? meta;

  const ApiResponse({
    required this.success,
    this.data,
    this.message,
    this.error,
    this.meta,
  });

  factory ApiResponse.success(
    T data, {
    String? message,
    Map<String, dynamic>? meta,
  }) {
    return ApiResponse(success: true, data: data, message: message, meta: meta);
  }

  factory ApiResponse.failure(String error) {
    return ApiResponse(success: false, error: error);
  }
}

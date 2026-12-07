import 'dart:convert';
import 'dart:typed_data';

/// The cloud wire protocol is deliberately independent of manual formats 1/2.
const cloudMagic = 'PlanAct Cloud Backup';
const cloudAlgorithm = 'AES-256-GCM/HKDF-SHA256';
const cloudHkdfInfo = 'PlanAct/cloud-backup/v1';
const cloudHeaderLimit = 4 * 1024;
const cloudWireLimit = 96 * 1024 * 1024;
const cloudPlaintextLimit = 64 * 1024 * 1024;

class CloudFormatException implements Exception {
  const CloudFormatException();
  @override
  String toString() => 'Invalid cloud backup';
}

String cloudEncode(List<int> bytes) =>
    base64Url.encode(bytes).replaceAll('=', '');

Uint8List cloudDecode(String text, {required int maxBytes, int? exactBytes}) {
  if (text.length > (maxBytes * 4 + 2) ~/ 3 ||
      !RegExp(r'^[A-Za-z0-9_-]*$').hasMatch(text)) {
    throw const CloudFormatException();
  }
  try {
    final bytes = base64Url.decode(base64Url.normalize(text));
    if (bytes.length > maxBytes ||
        (exactBytes != null && bytes.length != exactBytes) ||
        cloudEncode(bytes) != text) {
      throw const CloudFormatException();
    }
    return bytes;
  } on FormatException {
    throw const CloudFormatException();
  }
}

void cloudId(String value) => cloudDecode(value, maxBytes: 16, exactBytes: 16);

/// Only flat protocol objects are accepted. Decode each key before checking
/// uniqueness, so escaped aliases cannot bypass duplicate-member rejection.
Map<String, Object> cloudObject(String text, Set<String> members) {
  final token = RegExp(
    r'"(?:[^"\\\x00-\x1f]|\\(?:["\\/bfnrt]|u[0-9a-fA-F]{4}))*"|-?(?:0|[1-9][0-9]*)',
  );
  var offset = 0;
  void whitespace() {
    while (offset < text.length && ' \t\r\n'.contains(text[offset])) {
      offset++;
    }
  }

  void expect(String value) {
    whitespace();
    if (offset >= text.length || text[offset++] != value) {
      throw const CloudFormatException();
    }
  }

  Object scalar() {
    whitespace();
    final match = token.matchAsPrefix(text, offset);
    if (match == null) throw const CloudFormatException();
    offset = match.end;
    try {
      final value = jsonDecode(match.group(0)!);
      if (value is String || value is int) return value as Object;
    } catch (_) {
      throw const CloudFormatException();
    }
    throw const CloudFormatException();
  }

  final result = <String, Object>{};
  expect('{');
  for (var index = 0; index < members.length; index++) {
    if (index != 0) expect(',');
    final key = scalar();
    if (key is! String || !members.contains(key) || result.containsKey(key)) {
      throw const CloudFormatException();
    }
    expect(':');
    result[key] = scalar();
  }
  expect('}');
  whitespace();
  if (offset != text.length) throw const CloudFormatException();
  return result;
}

class CloudHeader {
  CloudHeader({
    required this.backupId,
    required this.collectionId,
    required this.keyId,
    required this.salt,
    required this.nonce,
    required this.schemaVersion,
    required this.appVersion,
    required this.createdAt,
    required this.payloadBytes,
  }) {
    cloudId(backupId);
    cloudId(collectionId);
    cloudId(keyId);
    cloudDecode(salt, maxBytes: 32, exactBytes: 32);
    cloudDecode(nonce, maxBytes: 12, exactBytes: 12);
    if (schemaVersion <= 0 ||
        payloadBytes <= 0 ||
        payloadBytes > cloudPlaintextLimit ||
        appVersion.isEmpty ||
        utf8.encode(appVersion).length > 128 ||
        !createdAt.isUtc ||
        createdAt.year < 0 ||
        createdAt.year > 9999 ||
        createdAt.microsecond != 0) {
      throw const CloudFormatException();
    }
  }

  final String backupId, collectionId, keyId, salt, nonce, appVersion;
  final int schemaVersion, payloadBytes;
  final DateTime createdAt;

  static const members = {
    'magic',
    'version',
    'algorithm',
    'backupId',
    'collectionId',
    'keyId',
    'salt',
    'nonce',
    'schemaVersion',
    'appVersion',
    'createdAt',
    'rawTextPolicy',
    'payloadBytes',
  };

  Uint8List encode() => Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'magic': cloudMagic,
        'version': 1,
        'algorithm': cloudAlgorithm,
        'backupId': backupId,
        'collectionId': collectionId,
        'keyId': keyId,
        'salt': salt,
        'nonce': nonce,
        'schemaVersion': schemaVersion,
        'appVersion': appVersion,
        'createdAt': createdAt.toIso8601String(),
        'rawTextPolicy': 'redacted',
        'payloadBytes': payloadBytes,
      }),
    ),
  );

  static CloudHeader decode(List<int> bytes) {
    if (bytes.length > cloudHeaderLimit) throw const CloudFormatException();
    try {
      final map = cloudObject(utf8.decode(bytes), members);
      if (map['magic'] != cloudMagic ||
          map['version'] != 1 ||
          map['algorithm'] != cloudAlgorithm ||
          map['rawTextPolicy'] != 'redacted') {
        throw const CloudFormatException();
      }
      final date = map['createdAt'] as String;
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$')
          .hasMatch(date)) {
        throw const CloudFormatException();
      }
      final createdAt = DateTime.parse(date);
      if (createdAt.toIso8601String() != date) {
        throw const CloudFormatException();
      }
      return CloudHeader(
        backupId: map['backupId'] as String,
        collectionId: map['collectionId'] as String,
        keyId: map['keyId'] as String,
        salt: map['salt'] as String,
        nonce: map['nonce'] as String,
        schemaVersion: map['schemaVersion'] as int,
        appVersion: map['appVersion'] as String,
        createdAt: createdAt,
        payloadBytes: map['payloadBytes'] as int,
      );
    } catch (_) {
      throw const CloudFormatException();
    }
  }
}

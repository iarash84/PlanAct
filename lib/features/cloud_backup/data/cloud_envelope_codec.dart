import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../application/cloud_backup_contracts.dart';
import '../domain/cloud_format.dart';

class SecureCloudRandom implements CloudRandomSource {
  final Random _random = Random.secure();
  @override
  Uint8List bytes(int length) => Uint8List.fromList(
    List<int>.generate(length, (_) => _random.nextInt(256)),
  );
}

class CloudDecryptedCandidate {
  const CloudDecryptedCandidate(this.header, this.plaintext);
  final CloudHeader header;
  final Uint8List plaintext;
}

/// Authenticated envelope only: successful decryption is NOT SQLite validation.
class CloudEnvelopeCodec {
  CloudEnvelopeCodec({
    required int validatorMaxPayloadBytes,
    required this.registry,
    CloudRandomSource? random,
  }) : maxPayloadBytes = min(validatorMaxPayloadBytes, cloudPlaintextLimit),
       random = random ?? SecureCloudRandom() {
    if (maxPayloadBytes <= 0) {
      throw ArgumentError.value(validatorMaxPayloadBytes);
    }
  }
  final int maxPayloadBytes;
  final CloudParameterRegistry registry;
  final CloudRandomSource random;
  final _aes = AesGcm.with256bits();
  final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  Future<SecretKey> _key(Uint8List rootKey, CloudHeader header) {
    if (rootKey.length != 32) throw const CloudFormatException();
    return _hkdf.deriveKey(
      secretKey: SecretKey(rootKey),
      nonce: cloudDecode(header.salt, maxBytes: 32, exactBytes: 32),
      info: utf8.encode(cloudHkdfInfo),
    );
  }

  Future<Uint8List> encrypt({
    required Uint8List plaintext,
    required Uint8List rootKey,
    required String collectionId,
    required String keyId,
    required int schemaVersion,
    required String appVersion,
    required DateTime createdAt,
  }) async {
    if (rootKey.length != 32 ||
        plaintext.isEmpty ||
        plaintext.length > maxPayloadBytes) {
      throw const CloudFormatException();
    }
    final header = CloudHeader(
      backupId: cloudEncode(random.bytes(16)),
      collectionId: collectionId,
      keyId: keyId,
      salt: cloudEncode(random.bytes(32)),
      nonce: cloudEncode(random.bytes(12)),
      schemaVersion: schemaVersion,
      appVersion: appVersion,
      createdAt: createdAt,
      payloadBytes: plaintext.length,
    );
    // Reject a broken random source before producing any ciphertext.
    await registry.reserve(header);
    final aad = header.encode();
    if (aad.length > cloudHeaderLimit) throw const CloudFormatException();
    final box = await _aes.encrypt(
      plaintext,
      secretKey: await _key(rootKey, header),
      nonce: cloudDecode(header.nonce, maxBytes: 12, exactBytes: 12),
      aad: aad,
    );
    final wire = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'header': cloudEncode(aad),
          'ciphertext': cloudEncode(box.cipherText),
          'tag': cloudEncode(box.mac.bytes),
        }),
      ),
    );
    if (wire.length > cloudWireLimit) throw const CloudFormatException();
    return wire;
  }

  Future<CloudDecryptedCandidate> decrypt(
    Uint8List wire,
    Uint8List rootKey,
  ) async {
    if (wire.length > cloudWireLimit || rootKey.length != 32) {
      throw const CloudFormatException();
    }
    try {
      final map = cloudObject(utf8.decode(wire), {
        'header',
        'ciphertext',
        'tag',
      });
      final aad = cloudDecode(
        map['header'] as String,
        maxBytes: cloudHeaderLimit,
      );
      final header = CloudHeader.decode(aad);
      if (header.payloadBytes > maxPayloadBytes) {
        throw const CloudFormatException();
      }
      final ciphertext = cloudDecode(
        map['ciphertext'] as String,
        maxBytes: maxPayloadBytes,
        exactBytes: header.payloadBytes,
      );
      final tag = cloudDecode(
        map['tag'] as String,
        maxBytes: 16,
        exactBytes: 16,
      );
      final plaintext = await _aes.decrypt(
        SecretBox(
          ciphertext,
          nonce: cloudDecode(header.nonce, maxBytes: 12, exactBytes: 12),
          mac: Mac(tag),
        ),
        secretKey: await _key(rootKey, header),
        aad: aad,
      );
      return CloudDecryptedCandidate(header, Uint8List.fromList(plaintext));
    } catch (_) {
      // Do not leak key material, ciphertext or provider details via exceptions.
      throw const CloudFormatException();
    }
  }
}

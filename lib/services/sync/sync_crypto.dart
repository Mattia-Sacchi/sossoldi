import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

class SyncCryptoException implements Exception {
  const SyncCryptoException(this.message);

  final String message;

  @override
  String toString() => 'SyncCryptoException: $message';
}

class KdfParams {
  const KdfParams({
    required this.memoryKiB,
    required this.iterations,
    required this.parallelism,
    required this.salt,
  });

  factory KdfParams.recommended() => KdfParams(
    memoryKiB: 19456,
    iterations: 2,
    parallelism: 1,
    salt: SyncCrypto.randomBytes(16),
  );

  final int memoryKiB;
  final int iterations;
  final int parallelism;
  final Uint8List salt;

  Map<String, Object?> toJson() => {
    'alg': 'argon2id',
    'memoryKiB': memoryKiB,
    'iterations': iterations,
    'parallelism': parallelism,
    'salt': base64.encode(salt),
  };
}

class PasswordKeys {
  const PasswordKeys({required this.authKey, required this.wrapKey});

  final Uint8List authKey;
  final Uint8List wrapKey;
}

class SyncCrypto {
  SyncCrypto._();

  static const int keyLength = 32;
  static const int _nonceLength = 12;
  static const int _version = 1;
  static final Random _random = Random.secure();

  static Uint8List randomBytes(int length) =>
      Uint8List.fromList(List.generate(length, (_) => _random.nextInt(256)));

  static Future<PasswordKeys> derivePasswordKeys(
    String password,
    KdfParams params,
  ) async {
    final master = await Isolate.run(
      () => argon2id(utf8.encode(password), params),
    );
    return PasswordKeys(
      authKey: hkdf(master, 'sossoldi-auth'),
      wrapKey: hkdf(master, 'sossoldi-wrap'),
    );
  }

  static Uint8List argon2id(List<int> password, KdfParams params) {
    final generator = Argon2BytesGenerator()
      ..init(
        Argon2Parameters(
          Argon2Parameters.ARGON2_id,
          Uint8List.fromList(params.salt),
          desiredKeyLength: keyLength,
          iterations: params.iterations,
          memory: params.memoryKiB,
          lanes: params.parallelism,
          version: Argon2Parameters.ARGON2_VERSION_13,
        ),
      );
    return generator.process(Uint8List.fromList(password));
  }

  static Uint8List hkdf(Uint8List ikm, String info) {
    final derivator = HKDFKeyDerivator(SHA256Digest())
      ..init(HkdfParameters(ikm, keyLength, null, utf8.encode(info)));
    final out = Uint8List(keyLength);
    derivator.deriveKey(null, 0, out, 0);
    return out;
  }

  static Uint8List seal(Uint8List key, List<int> plaintext, String aad) {
    _checkKey(key);
    final nonce = randomBytes(_nonceLength);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(KeyParameter(key), 128, nonce, utf8.encode(aad)),
      );
    final body = cipher.process(Uint8List.fromList(plaintext));
    return Uint8List.fromList([_version, ...nonce, ...body]);
  }

  static String _keyAad(String keyId) => 'sossoldi:key:v1:$keyId';

  static Uint8List wrapDataKey(
    Uint8List wrappingKey,
    Uint8List dataKey,
    String keyId,
  ) => seal(wrappingKey, dataKey, _keyAad(keyId));

  static void _checkKey(Uint8List key) {
    if (key.length != keyLength) {
      throw const SyncCryptoException('Invalid key length');
    }
  }

  static const String _base32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  static String formatRecoveryKey(Uint8List key) {
    final buffer = StringBuffer();
    var bits = 0, value = 0;
    for (final byte in key) {
      value = ((value << 8) | byte) & 0xffff;
      bits += 8;
      while (bits >= 5) {
        buffer.write(_base32[(value >> (bits - 5)) & 31]);
        bits -= 5;
      }
    }
    if (bits > 0) buffer.write(_base32[(value << (5 - bits)) & 31]);
    final chars = buffer.toString();
    return [
      for (var i = 0; i < chars.length; i += 4)
        chars.substring(i, min(i + 4, chars.length)),
    ].join('-');
  }
}

import 'dart:io';
import 'dart:typed_data';

/// Compact pure-Dart SHA-256 (FIPS 180-4) with streaming sink for zero-OOM file hashing.
class Sha256 {
  Sha256();

  static const List<int> _k = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  int _h0 = 0x6a09e667;
  int _h1 = 0xbb67ae85;
  int _h2 = 0x3c6ef372;
  int _h3 = 0xa54ff53a;
  int _h4 = 0x510e527f;
  int _h5 = 0x9b05688c;
  int _h6 = 0x1f83d9ab;
  int _h7 = 0x5be0cd19;

  final Uint8List _buffer = Uint8List(64);
  int _bufferLen = 0;
  int _totalBytes = 0;
  final Uint32List _w = Uint32List(64);

  void add(List<int> data, [int start = 0, int? end]) {
    final limit = end ?? data.length;
    var offset = start;
    while (offset < limit) {
      final space = 64 - _bufferLen;
      final remaining = limit - offset;
      final toCopy = remaining < space ? remaining : space;
      for (var i = 0; i < toCopy; i++) {
        _buffer[_bufferLen + i] = data[offset + i];
      }
      _bufferLen += toCopy;
      offset += toCopy;
      _totalBytes += toCopy;
      if (_bufferLen == 64) {
        _compress(_buffer);
        _bufferLen = 0;
      }
    }
  }

  String digestHex() {
    final bitLength = _totalBytes * 8;
    _buffer[_bufferLen++] = 0x80;
    if (_bufferLen > 56) {
      while (_bufferLen < 64) {
        _buffer[_bufferLen++] = 0;
      }
      _compress(_buffer);
      _bufferLen = 0;
    }
    while (_bufferLen < 56) {
      _buffer[_bufferLen++] = 0;
    }
    for (var i = 7; i >= 0; i--) {
      _buffer[56 + (7 - i)] = (bitLength >> (i * 8)) & 0xff;
    }
    _compress(_buffer);

    final out = StringBuffer();
    for (final word in [_h0, _h1, _h2, _h3, _h4, _h5, _h6, _h7]) {
      out.write((word & 0xffffffff).toRadixString(16).padLeft(8, '0'));
    }
    return out.toString();
  }

  void _compress(Uint8List block) {
    final w = _w;
    for (var i = 0; i < 16; i++) {
      final j = i * 4;
      w[i] = ((block[j] << 24) |
              (block[j + 1] << 16) |
              (block[j + 2] << 8) |
              block[j + 3]) &
          0xffffffff;
    }
    for (var i = 16; i < 64; i++) {
      final w15 = w[i - 15];
      final w2 = w[i - 2];
      final s0 = _rotr(w15, 7) ^ _rotr(w15, 18) ^ (w15 >> 3);
      final s1 = _rotr(w2, 17) ^ _rotr(w2, 19) ^ (w2 >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }

    var a = _h0;
    var b = _h1;
    var c = _h2;
    var d = _h3;
    var e = _h4;
    var f = _h5;
    var g = _h6;
    var h = _h7;

    for (var i = 0; i < 64; i++) {
      final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final temp1 = (h + s1 + ch + _k[i] + w[i]) & 0xffffffff;
      final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = (s0 + maj) & 0xffffffff;

      h = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xffffffff;
    }

    _h0 = (_h0 + a) & 0xffffffff;
    _h1 = (_h1 + b) & 0xffffffff;
    _h2 = (_h2 + c) & 0xffffffff;
    _h3 = (_h3 + d) & 0xffffffff;
    _h4 = (_h4 + e) & 0xffffffff;
    _h5 = (_h5 + f) & 0xffffffff;
    _h6 = (_h6 + g) & 0xffffffff;
    _h7 = (_h7 + h) & 0xffffffff;
  }

  static int _rotr(int x, int n) =>
      ((x >> n) | (x << (32 - n))) & 0xffffffff;

  static String hashBytes(List<int> bytes) {
    final hasher = Sha256();
    hasher.add(bytes);
    return hasher.digestHex();
  }

  static Future<String> hashFilePartial(File file, int fileSize) async {
    const sampleSize = 64 * 1024;
    if (fileSize <= sampleSize * 2) {
      return hashFileFull(file);
    }
    final hasher = Sha256();
    final raf = await file.open(mode: FileMode.read);
    try {
      final head = await raf.read(sampleSize);
      hasher.add(head);
      await raf.setPosition(fileSize - sampleSize);
      final tail = await raf.read(sampleSize);
      hasher.add(tail);
    } finally {
      await raf.close();
    }
    return '${fileSize}_${hasher.digestHex()}';
  }

  static Future<String> hashFileFull(File file) async {
    final hasher = Sha256();
    await for (final chunk in file.openRead()) {
      hasher.add(chunk);
    }
    return hasher.digestHex();
  }
}

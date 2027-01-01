import 'dart:convert';
import 'dart:typed_data';

import 'package:dart_nostr/nostr/instance/bech32/bech32.dart';
import 'package:dart_nostr/nostr/nips/nip19/tlv.dart';
import 'package:hex/hex.dart';
import 'package:test/test.dart';

void main() {
  final codec = NostrTLV();

  group('NIP-19 single-byte TLV lengths', () {
    for (final length in [0, 1, 127, 128, 255]) {
      test('encodes and decodes raw length $length', () {
        final value = Uint8List(length)..fillRange(0, length, 0x78);
        final expected = Uint8List.fromList([0x00, length, ...value]);
        final encoded = codec.encode([
          TLV(type: 0, length: length, value: value),
        ]);
        expect(encoded, orderedEquals(expected));

        final decoded = codec.decode(expected).single;
        expect(decoded.type, 0);
        expect(decoded.length, length);
        expect(decoded.value, orderedEquals(value));
      });
    }

    test('decodes consecutive TLVs and preserves repeated/unknown types', () {
      final first = List<int>.filled(128, 0x61);
      final last = List<int>.filled(255, 0x62);
      final fixture = Uint8List.fromList([
        1,
        128,
        ...first,
        255,
        0,
        1,
        255,
        ...last,
        3,
        1,
        0xff,
      ]);
      final decoded = codec.decode(fixture);
      expect(decoded.map((entry) => entry.type), [1, 255, 1, 3]);
      expect(decoded.map((entry) => entry.length), [128, 0, 255, 1]);
      expect(decoded[0].value, orderedEquals(first));
      expect(decoded[1].value, isEmpty);
      expect(decoded[2].value, orderedEquals(last));
      expect(decoded[3].value, [0xff]);
      expect(codec.encode(decoded), orderedEquals(fixture));
    });

    test('encodes actual UTF-8 byte counts rather than character counts', () {
      final utf8Bytes = Uint8List.fromList(utf8.encode('é' * 64));
      final encoded = codec.encode([
        TLV(type: 255, length: 64, value: utf8Bytes),
      ]);

      expect(encoded.take(2), [255, 128]);
      expect(codec.decode(encoded).single.length, 128);
      expect(utf8.decode(codec.decode(encoded).single.value), 'é' * 64);
    });

    test('roundtrips an empty TLV list', () {
      expect(codec.encode([]), isEmpty);
      expect(codec.decode(Uint8List(0)), isEmpty);
    });

    test('rejects values longer than 255 bytes', () {
      for (final length in [256, 1024]) {
        expect(
          () => codec.encode([
            TLV(type: 0, length: length, value: Uint8List(length)),
          ]),
          throwsArgumentError,
        );
      }
    });

    test('rejects types outside an unsigned byte', () {
      for (final type in [-1, 256]) {
        expect(
          () => codec.encode([TLV(type: type, length: 1, value: Uint8List(1))]),
          throwsArgumentError,
        );
      }
    });

    test('rejects truncated headers and values with FormatException', () {
      for (final bytes in [
        <int>[0x00],
        <int>[0x01, 0x00, 0x02],
        <int>[0x00, 0x02, 0x78],
        <int>[0x00, 0x80, ...List<int>.filled(127, 0x78)],
        <int>[0x00, 0xff, ...List<int>.filled(254, 0x78)],
      ]) {
        expect(
          () => codec.decode(Uint8List.fromList(bytes)),
          throwsFormatException,
        );
      }
    });
  });

  group('NIP-19 entity long-value compatibility', () {
    const author =
        '3bf0c63fcb93463407af97a5e5ee64fa883d107ef9e558472c4eb9aaaefa459d';
    const eventId =
        'abababababababababababababababababababababababababababababababab';
    final bech32 = NostrBech32();

    const prefix = 'wss://example.invalid/';
    final relays = [
      prefix + 'x' * (128 - prefix.length),
      prefix + 'y' * (255 - prefix.length),
    ];

    List<int> relayField(String relay) => [
          1,
          relay.length,
          ...ascii.encode(relay),
        ];

    test('nprofile interoperates with an external raw TLV fixture', () {
      final raw = [0, 32, ...HEX.decode(author), ...relays.expand(relayField)];
      final fixture = bech32.encodeBech32(HEX.encode(raw), 'nprofile');

      expect(bech32.decodeNprofileToMap(fixture), {
        'pubkey': author,
        'relays': relays,
      });
      final generated = bech32.encodeNProfile(
        pubkey: author,
        userRelays: relays,
      );
      expect(bech32.decodeBech32(generated).first, HEX.encode(raw));

      final unknown = bech32.encodeBech32(
        HEX.encode([...raw, 99, 1, 0xff]),
        'nprofile',
      );
      expect(bech32.decodeNprofileToMap(unknown)['relays'], relays);
    });

    test('nevent encodes and decodes long relay entries', () {
      final raw = [
        0,
        32,
        ...HEX.decode(eventId),
        ...relays.expand(relayField),
        2,
        32,
        ...HEX.decode(author),
      ];
      final fixture = bech32.encodeBech32(HEX.encode(raw), 'nevent');
      expect(bech32.decodeNeventToMap(fixture), {
        'eventId': eventId,
        'pubkey': author,
        'relays': relays,
      });
      final generated = bech32.encodeNevent(
        eventId: eventId,
        pubkey: author,
        userRelays: relays,
      );
      expect(bech32.decodeBech32(generated).first, HEX.encode(raw));
    });

    test('naddr roundtrips long identifiers and repeated relays', () {
      // Do not constrain naddr type ordering/mapping here: #22 owns that fix.
      for (final length in [128, 255]) {
        final identifier = 'x' * length;
        final addr = bech32.encodeNAddr(
          kind: 30023,
          authorPubkey: author,
          identifier: identifier,
          userRelays: relays,
        );
        final decoded = bech32.decodeNaddrToMap(addr);
        expect(decoded['kind'], 30023);
        expect(decoded['pubkey'], author);
        expect(decoded['identifier'], identifier);
        expect(decoded['relays'], relays);
      }
    });

    test('rejects oversized values through the entity encoders', () {
      final longRelay = prefix + 'x' * (256 - prefix.length);
      expect(
        () => bech32.encodeNProfile(pubkey: author, userRelays: [longRelay]),
        throwsArgumentError,
      );
      expect(
        () => bech32.encodeNevent(
          eventId: eventId,
          pubkey: author,
          userRelays: [longRelay],
        ),
        throwsArgumentError,
      );
      expect(
        () => bech32.encodeNAddr(
          kind: 30023,
          authorPubkey: author,
          identifier: 'x' * 256,
        ),
        throwsArgumentError,
      );
    });

    test('rejects a truncated external relay value', () {
      final truncated = [
        0,
        32,
        ...HEX.decode(author),
        1,
        128,
        ...List<int>.filled(127, 0x78),
      ];
      final fixture = bech32.encodeBech32(HEX.encode(truncated), 'nprofile');
      expect(() => bech32.decodeNprofileToMap(fixture), throwsFormatException);
    });
  });
}

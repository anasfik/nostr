import 'dart:typed_data';

import 'package:dart_nostr/nostr/model/tlv.dart';

export 'package:dart_nostr/nostr/model/tlv.dart' show TLV;

/// TLV codec contract used by the NIP-19 entity helpers.
abstract class TLVBase {
  /// Decodes raw bytes into a list of TLV entries.
  List<TLV> decode(Uint8List data);

  /// Encodes a list of TLV entries into raw bytes.
  Uint8List encode(List<TLV> tlvList);
}

/// {@template nostr_tlv}
/// This class is responsible for handling the tlv.
/// {@endtemplate}
class NostrTLV implements TLVBase {
  /// Decodes a list of NIP-19 TLVs, each with one type and length byte.
  @override
  List<TLV> decode(Uint8List data) {
    final tlvList = <TLV>[];
    var offset = 0;
    while (offset < data.length) {
      if (data.length - offset < 2) {
        throw FormatException('Truncated NIP-19 TLV header at byte $offset');
      }
      final type = data[offset++];
      final length = data[offset++];
      if (length > data.length - offset) {
        throw FormatException('Truncated NIP-19 TLV value at byte $offset');
      }
      final value = data.sublist(offset, offset + length);
      offset += length;
      tlvList.add(TLV(type: type, length: length, value: value));
    }
    return tlvList;
  }

  /// Encodes NIP-19 TLVs using the actual value byte length.
  @override
  Uint8List encode(List<TLV> tlvList) {
    final bytes = BytesBuilder(copy: false);
    for (final tlv in tlvList) {
      if (tlv.type < 0 || tlv.type > 0xff) {
        throw ArgumentError.value(tlv.type, 'type', 'must fit in a byte');
      }
      final length = tlv.value.length;
      if (length > 0xff) {
        throw ArgumentError.value(length, 'value.length', 'must fit in a byte');
      }
      bytes
        ..addByte(tlv.type)
        ..addByte(length)
        ..add(tlv.value);
    }
    return bytes.takeBytes();
  }
}

import 'package:dart_nostr/nostr/core/utils.dart';
import 'package:dart_nostr/nostr/instance/bech32/bech32.dart';
import 'package:dart_nostr/nostr/model/debug_options.dart';
import 'package:dart_nostr/nostr/nips/nip21/nip21.dart';
import 'package:test/test.dart';

void main() {
  late NostrBech32 bech32;
  late NostrNip21 nip21;

  setUp(() {
    final logger = NostrLogger(passedDebugOptions: NostrDebugOptions.general());
    logger.disableLogs();
    bech32 = NostrBech32(logger: logger);
    nip21 = NostrNip21(bech32: bech32);
  });

  group('NIP-19 naddr', () {
    const kind = 30023;
    const author =
        '3bf0c63fcb93463407af97a5e5ee64fa883d107ef9e558472c4eb9aaaefa459d';
    const identifier = 'my-article-slug';
    const relays = ['wss://relay.damus.io'];

    test('encode/decode roundtrip with all fields', () {
      final naddr = bech32.encodeNAddr(
        kind: kind,
        authorPubkey: author,
        identifier: identifier,
        userRelays: relays,
      );

      expect(naddr, startsWith('naddr1'));

      final decoded = bech32.decodeNaddrToMap(naddr);

      expect(decoded['kind'], kind);
      expect(decoded['pubkey'], author);
      expect(decoded['identifier'], identifier);
      expect(decoded['relays'], relays);
    });

    test('roundtrip without identifier and relays', () {
      final naddr = bech32.encodeNAddr(
        kind: 0,
        authorPubkey: author,
      );

      final decoded = bech32.decodeNaddrToMap(naddr);

      expect(decoded['kind'], 0);
      expect(decoded['identifier'], isEmpty);
      expect(decoded['relays'], isEmpty);
    });

    test('matches the NIP-21 example', () {
      const example =
          'naddr1qqyrzwrxvc6ngvfkqyghwumn8ghj7enfv96x5ctx9e3k7mgzyqalp33'
          'lewf5vdq847t6te0wvnags0gs0mu72kz8938tn24wlfze6qcyqqq823cph95ag';

      final naddr = bech32.encodeNAddr(
        kind: kind,
        authorPubkey: author,
        identifier: '18ff5416',
        userRelays: ['wss://fiatjaf.com'],
      );
      expect(naddr, example);

      final decoded = bech32.decodeNaddrToMap(example);
      expect(decoded['kind'], kind);
      expect(decoded['pubkey'], author);
      expect(decoded['identifier'], '18ff5416');
      expect(decoded['relays'], ['wss://fiatjaf.com']);
    });

    test('keeps an empty identifier', () {
      const expected = 'naddr1qqqqygpm7rrrljungc6q0tuh5hj7ue863q'
          '73qlheu4vywtzwhx42a7j9n5psgqqqyufq56qztl';

      final naddr = bech32.encodeNAddr(kind: 10002, authorPubkey: author);
      expect(naddr, expected);
      expect(bech32.decodeNaddrToMap(naddr)['identifier'], isEmpty);
    });

    test('rejects invalid kinds', () {
      expect(
        () => bech32.encodeNAddr(kind: -1, authorPubkey: author),
        throwsArgumentError,
      );
      expect(
        () => bech32.encodeNAddr(kind: 0x100000000, authorPubkey: author),
        throwsArgumentError,
      );
    });
  });

  group('NIP-19 nevent and key entities', () {
    const author =
        '3bf0c63fcb93463407af97a5e5ee64fa883d107ef9e558472c4eb9aaaefa459d';

    test('nevent roundtrip preserves event id, author and relays', () {
      final nevent = bech32.encodeNevent(
        eventId: 'ab' * 32,
        pubkey: author,
        userRelays: ['wss://relay.damus.io', 'wss://nos.lol'],
      );

      expect(nevent, startsWith('nevent1'));

      final decoded = bech32.decodeNeventToMap(nevent);

      expect(decoded['eventId'], 'ab' * 32);
      expect(decoded['pubkey'], author);
      expect(decoded['relays'], ['wss://relay.damus.io', 'wss://nos.lol']);
    });

    test('npub/nsec roundtrip', () {
      const privateKey =
          '7f7ff03d123792d6ac594bfa67bf6d0c0ab55b6b1fdb6249303fe861f1ccba9a';
      final nsec = bech32.encodePrivateKeyToNsec(privateKey);
      expect(nsec, startsWith('nsec1'));
      expect(bech32.decodeNsecKeyToPrivateKey(nsec), privateKey);

      final npub = bech32.encodePublicKeyToNpub(author);
      expect(npub, startsWith('npub1'));
      expect(bech32.decodeNpubKeyToPublicKey(npub), author);
    });
  });

  group('NIP-21', () {
    test('parses nostr:npub URIs', () {
      final npub = bech32.encodePublicKeyToNpub('a' * 64);
      final parsed = nip21.parse('nostr:$npub');

      expect(parsed['hrp'], 'npub');
      expect(parsed['entity'], npub);
    });

    test('tolerates bare entities without scheme', () {
      final npub = bech32.encodePublicKeyToNpub('b' * 64);
      final parsed = nip21.parse(npub);

      expect(parsed['hrp'], 'npub');
    });

    test('isNostrUri validates', () {
      final npub = bech32.encodePublicKeyToNpub('c' * 64);
      expect(nip21.isNostrUri('nostr:$npub'), isTrue);
      expect(nip21.isNostrUri(npub), isTrue);
      expect(nip21.isNostrUri('nostr:not-a-thing'), isFalse);
      expect(nip21.isNostrUri(''), isFalse);
    });

    test('builds URI from entity', () {
      final npub = bech32.encodePublicKeyToNpub('d' * 64);
      expect(nip21.build(npub), 'nostr:$npub');
      expect(() => nip21.build('garbage'), throwsArgumentError);
    });

    test('parseFully decodes nprofile entities', () {
      const pubkey =
          '3bf0c63fcb93463407af97a5e5ee64fa883d107ef9e558472c4eb9aaaefa459d';
      final nprofile =
          bech32.encodeNProfile(pubkey: pubkey, userRelays: ['wss://r.io']);

      final full = nip21.parseFully('nostr:$nprofile');

      expect((full['decoded'] as Map)['pubkey'], pubkey);
    });

    test('parseFully decodes naddr entities', () {
      const author =
          '3bf0c63fcb93463407af97a5e5ee64fa883d107ef9e558472c4eb9aaaefa459d';
      final naddr = bech32.encodeNAddr(
        kind: 30023,
        authorPubkey: author,
        identifier: 'slug',
      );

      final full = nip21.parseFully('nostr:$naddr');
      final decoded = full['decoded'] as Map;

      expect(decoded['kind'], 30023);
      expect(decoded['identifier'], 'slug');
    });

    test('rejects malformed uris', () {
      expect(() => nip21.parse('nostr:'), throwsArgumentError);
      expect(() => nip21.parse('https://example.com'), throwsArgumentError);
      expect(() => nip21.parse(''), throwsArgumentError);
    });
  });
}

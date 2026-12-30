import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_feedback/src/cues.dart';
import 'package:liquid_feedback/src/sound_assets.dart';

import '../tool/generate_sounds.dart';
import '../tool/tap_synth.dart';
import 'support/crc32.dart';

void _expectValidPcmWav(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
  expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
  expect(String.fromCharCodes(bytes.sublist(12, 16)), 'fmt ');
  expect(data.getUint32(16, Endian.little), 16);
  expect(data.getUint16(20, Endian.little), 1, reason: 'PCM format');
  expect(data.getUint16(22, Endian.little), 1, reason: 'mono');
  expect(data.getUint32(24, Endian.little), 44100, reason: '44.1 kHz');
  expect(data.getUint32(28, Endian.little), 44100 * 2);
  expect(data.getUint16(32, Endian.little), 2);
  expect(data.getUint16(34, Endian.little), 16, reason: '16-bit');
  expect(String.fromCharCodes(bytes.sublist(36, 40)), 'data');
  expect(data.getUint32(40, Endian.little), bytes.length - 44);
  expect(bytes.length, greaterThan(44));
}

const Map<String, ({int length, int crc})> _pinnedFingerprints = {
  'tap_0.wav': (length: 12392, crc: 0x23a6bc5a),
  'tap_1.wav': (length: 12392, crc: 0x4ffbfbba),
  'tap_2.wav': (length: 12392, crc: 0xa20f88b4),
  'tap_3.wav': (length: 12392, crc: 0xeaba92a7),
  'tap_4.wav': (length: 12392, crc: 0x4cdf28da),
  'thump_0.wav': (length: 37088, crc: 0x50698744),
  'thump_1.wav': (length: 37088, crc: 0x38249a6e),
  'thump_2.wav': (length: 37088, crc: 0xdfb0b609),
  'thump_3.wav': (length: 37088, crc: 0x84f8482c),
  'thump_4.wav': (length: 37088, crc: 0x87cdada4),
  'cancel_0.wav': (length: 24740, crc: 0xb3ebd28d),
  'cancel_1.wav': (length: 24740, crc: 0xacd05636),
  'cancel_2.wav': (length: 24740, crc: 0x96297fc1),
  'cancel_3.wav': (length: 24740, crc: 0xdcb95595),
  'cancel_4.wav': (length: 24740, crc: 0x1e301faf),
  'success_0.wav': (length: 151358, crc: 0x0ec08baa),
  'success_1.wav': (length: 152312, crc: 0x606d8e09),
  'success_2.wav': (length: 151126, crc: 0x1b74198e),
  'success_3.wav': (length: 152384, crc: 0x6b6273e8),
  'success_4.wav': (length: 152048, crc: 0xbc74e91d),
  'error_0.wav': (length: 55608, crc: 0xa685f860),
  'error_1.wav': (length: 55582, crc: 0x61325af2),
  'error_2.wav': (length: 55474, crc: 0x790b9b9f),
  'error_3.wav': (length: 55500, crc: 0x433991e4),
  'error_4.wav': (length: 55804, crc: 0x1e324d69),
  'attention_0.wav': (length: 39734, crc: 0x685a7362),
  'attention_1.wav': (length: 39734, crc: 0x1b372cb8),
  'attention_2.wav': (length: 39734, crc: 0x9ea1349e),
  'attention_3.wav': (length: 39734, crc: 0xa94f52ac),
  'attention_4.wav': (length: 39734, crc: 0xbad12c69),
};

void main() {
  group('checked-in sound assets', () {
    test(
      'all 30 WAVs exist, are 44.1 kHz mono 16-bit PCM, and match generator',
      () {
        final expectedNames = <String>{};
        for (final cue in LdSoundCue.values) {
          for (var variant = 0; variant < ldSoundVariantCount; variant++) {
            final fileName = ldSoundAssetFileName(cue, variant);
            expectedNames.add(fileName);
            final file = File('$ldSoundAssetDirectory/$fileName');
            expect(file.existsSync(), isTrue, reason: '$fileName missing');
            final checkedIn = file.readAsBytesSync();
            _expectValidPcmWav(checkedIn);
            expect(
              checkedIn,
              generateSoundWav(cue, variant),
              reason: '$fileName does not match tool/generate_sounds.dart',
            );
            final pinned = _pinnedFingerprints[fileName];
            expect(
              pinned,
              isNotNull,
              reason: '$fileName missing pinned fingerprint',
            );
            expect(
              checkedIn.length,
              pinned!.length,
              reason: '$fileName length',
            );
            expect(crc32(checkedIn), pinned.crc, reason: '$fileName CRC32');
          }
        }
        final directoryNames = Directory(ldSoundAssetDirectory)
            .listSync()
            .whereType<File>()
            .map((file) => file.uri.pathSegments.last)
            .toSet();
        expect(directoryNames, expectedNames);
        expect(_pinnedFingerprints.length, 30);
      },
    );

    test(
      'single deterministic synth variants match reference fingerprints',
      () {
        final tap = TapSynth.encodeWav(TapSynth.synthTap());
        expect(tap.length, 12392);
        expect(crc32(tap), 0x451675d9);

        final thump = TapSynth.encodeWav(TapSynth.synthThump());
        expect(thump.length, 37088);
        expect(crc32(thump), 0xcabb67ad);

        final cancel = TapSynth.encodeWav(TapSynth.synthCancel());
        expect(cancel.length, 24740);
        expect(crc32(cancel), 0xafbedfe9);
      },
    );
  });
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora_ai_app/core/network/sse_stream_reader.dart';

void main() {
  test('decodes accented text and emoji across byte chunks', () async {
    final bytes = utf8.encode('data: "café 👋🏽"\n\ndata: [DONE]\n\n');
    final chunks =
        Stream.fromIterable(bytes.map((byte) => Uint8List.fromList([byte])));
    final events = await SseStreamReader.parseStream(chunks).toList();
    expect(events, [isA<SseTokenEvent>(), isA<SseEndEvent>()]);
    expect((events.first as SseTokenEvent).token, 'café 👋🏽');
  });
}

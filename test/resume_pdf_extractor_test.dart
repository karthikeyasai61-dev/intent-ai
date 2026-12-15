import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:regain_ai/features/career/data/resume_pdf_extractor.dart';

void main() {
  test('ResumePdfExtractor throws on empty bytes', () {
    expect(
      () => ResumePdfExtractor.extractText(Uint8List(0)),
      throwsA(isA<PdfExtractionException>()),
    );
  });

  test('ResumePdfExtractor throws on invalid PDF bytes', () {
    expect(
      () => ResumePdfExtractor.extractText(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<PdfExtractionException>()),
    );
  });
}

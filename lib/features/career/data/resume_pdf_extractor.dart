import 'dart:typed_data';
import 'package:syncfusion_flutter_pdf/pdf.dart';

class PdfExtractionException implements Exception {
  PdfExtractionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Extracts plain text from PDF bytes using `syncfusion_flutter_pdf`.
abstract final class ResumePdfExtractor {
  static String extractText(Uint8List pdfBytes) {
    if (pdfBytes.isEmpty) {
      throw PdfExtractionException('Selected PDF file is empty.');
    }

    late final PdfDocument document;
    try {
      document = PdfDocument(inputBytes: pdfBytes);
    } catch (e) {
      throw PdfExtractionException('Could not read PDF file: $e');
    }

    try {
      final extractor = PdfTextExtractor(document);
      final text = extractor.extractText().trim();
      if (text.length < 20) {
        throw PdfExtractionException(
          'Could not extract enough readable text from this PDF. '
          'If it is a scanned image PDF, please upload a text-based PDF.',
        );
      }
      return text;
    } finally {
      document.dispose();
    }
  }
}

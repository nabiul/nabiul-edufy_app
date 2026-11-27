import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:printing/printing.dart';
import 'dart:typed_data';

import '../config/api_config.dart';

class PdfTranscriptScreen extends StatelessWidget {
  const PdfTranscriptScreen({
    required this.token,
    required this.query,
    this.path = '/academic/transcripts/pdf',
    super.key,
  });

  final String token;
  final Map<String, dynamic> query;
  final String path;

  Future<Uint8List> _loadPdf() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path').replace(
      queryParameters: query.map((key, value) => MapEntry(key, '$value')),
    );
    final response = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/pdf'},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Could not load transcript PDF (${response.statusCode}).',
      );
    }
    return response.bodyBytes;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Transcript PDF')),
    body: FutureBuilder<Uint8List>(
      future: _loadPdf(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return PdfPreview.builder(
          build: (_) async => snapshot.data!,
          canChangeOrientation: false,
          canChangePageFormat: false,
          allowPrinting: true,
          allowSharing: true,
          pagesBuilder: (context, pages) => ListView.builder(
            padding: const EdgeInsets.only(bottom: 20),
            itemCount: pages.length,
            itemBuilder: (context, index) {
              final page = pages[index];
              return Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 5,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 5,
                  panEnabled: true,
                  scaleEnabled: true,
                  boundaryMargin: const EdgeInsets.all(80),
                  child: AspectRatio(
                    aspectRatio: page.aspectRatio,
                    child: Image(image: page.image, fit: BoxFit.contain),
                  ),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

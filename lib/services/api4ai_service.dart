import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

class API4AIService {
  static const String _apiKey =
      "620fecd06dmsh41d33db834f1052p17de5ejsnc3888f16a127";

  static const String _apiUrl = "https://ocr43.p.rapidapi.com/v1/results";
  static const String _apiHost = "ocr43.p.rapidapi.com";

  static Future<String> extractText(File imageFile) async {
    try {
      if (_apiKey.isEmpty || _apiKey == "YOUR_RAPIDAPI_KEY_HERE") {
        debugPrint("API4AI: API key not configured!");
        return "";
      }

      debugPrint("API4AI: Starting OCR...");

      final compressedBytes = await _compressImage(imageFile);
      debugPrint(
          "API4AI: Image size = ${(compressedBytes.length / 1024).toStringAsFixed(2)} KB");

      var request = http.MultipartRequest('POST', Uri.parse(_apiUrl));

      request.headers['X-RapidAPI-Key'] = _apiKey;
      request.headers['X-RapidAPI-Host'] = _apiHost;

      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          compressedBytes,
          filename: 'image.jpg',
        ),
      );

      debugPrint("API4AI: Sending request...");

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      debugPrint("API4AI: Response Status: ${response.statusCode}");

      if (response.statusCode != 200) {
        debugPrint("API4AI HTTP Error: ${response.body}");
        return "";
      }

      final data = jsonDecode(response.body);

      final preview = response.body.length > 500
          ? response.body.substring(0, 500)
          : response.body;
      debugPrint("API4AI: Response Preview: $preview");

      final results = data['results'] as List?;
      if (results == null || results.isEmpty) {
        debugPrint("API4AI: No results found");
        return "";
      }

      final firstResult = results[0];
      final entities = firstResult['entities'] as List?;
      if (entities == null || entities.isEmpty) {
        debugPrint("API4AI: No entities found");
        return "";
      }

      String allText = "";
      for (var entity in entities) {
        final objects = entity['objects'] as List?;
        if (objects == null) continue;

        for (var obj in objects) {
          final objEntities = obj['entities'] as List?;
          if (objEntities == null) continue;

          for (var objEntity in objEntities) {
            final text = objEntity['text'] as String?;
            if (text != null && text.isNotEmpty) {
              allText += "$text\n";
            }
          }
        }
      }

      if (allText.trim().isEmpty) {
        debugPrint("API4AI: No text extracted");
        return "";
      }

      debugPrint("API4AI: SUCCESS! Text length = ${allText.length}");
      return allText.trim();
    } catch (e, stack) {
      debugPrint("API4AI Exception: $e");
      debugPrint("Stack: $stack");
      return "";
    }
  }

  static Future<Uint8List> _compressImage(File imageFile) async {
    try {
      final originalBytes = await imageFile.readAsBytes();

      if (originalBytes.length < 500 * 1024) {
        return originalBytes;
      }

      final image = img.decodeImage(originalBytes);
      if (image == null) return originalBytes;

      img.Image resized = image;
      if (image.width > 1500) {
        resized = img.copyResize(image, width: 1500);
      }

      return Uint8List.fromList(img.encodeJpg(resized, quality: 85));
    } catch (e) {
      debugPrint("Compression failed: $e");
      return await imageFile.readAsBytes();
    }
  }
}

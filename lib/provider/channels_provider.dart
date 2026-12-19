import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../model/channel.dart';
import '../model/stream_source.dart';

class ChannelsProvider with ChangeNotifier {
  static const streamsCatalogUrl =
      'https://raw.githubusercontent.com/kananinirav/Indian-IPTV-App/refs/heads/master/data/streams.csv';

  List<Channel> channels = [];
  List<Channel> filteredChannels = [];

  Future<List<StreamSource>> fetchStreamSources() async {
    final response = await http.get(Uri.parse(streamsCatalogUrl));
    if (response.statusCode != 200) {
      throw Exception('Failed to load stream sources');
    }

    final sources = <StreamSource>[];
    final lines = response.body.split('\n');

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.toLowerCase().startsWith('name,')) {
        continue;
      }

      final commaIndex = trimmed.indexOf(',');
      if (commaIndex == -1) continue;

      final name = trimmed.substring(0, commaIndex).trim();
      final streamUrl = trimmed.substring(commaIndex + 1).trim();
      if (name.isNotEmpty && streamUrl.isNotEmpty) {
        sources.add(StreamSource(name: name, streamUrl: streamUrl));
      }
    }

    return sources;
  }

  Future<List<Channel>> fetchM3UFile(String sourceUrl) async {
    final uri = Uri.tryParse(sourceUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw FormatException('Enter a valid HTTP or HTTPS playlist URL.');
    }

    final response = await http.get(uri);
    if (response.statusCode != 200) {
      throw Exception('Failed to load M3U file (' + response.statusCode.toString() + ')');
    }
    return parseM3UText(response.body);
  }

  List<Channel> parseM3UText(String fileText) {
    channels.clear();
    filteredChannels.clear();

    final normalized = fileText.replaceFirst('\uFEFF', '');
    final lines = normalized.split(RegExp(r'\r?\n'));

    String? name;
    var logoUrl = getDefaultLogoUrl();

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      if (line.startsWith('#EXTINF:')) {
        name = extractChannelName(line);
        logoUrl = extractLogoUrl(line) ?? getDefaultLogoUrl();
      } else if (!line.startsWith('#') && name != null) {
        final uri = Uri.tryParse(line);
        if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
          channels.add(Channel(
            name: name,
            logoUrl: logoUrl,
            streamUrl: line,
          ));
        }
        name = null;
        logoUrl = getDefaultLogoUrl();
      }
    }

    filteredChannels = List.from(channels);
    return List<Channel>.from(channels);
  }

  String getDefaultLogoUrl() {
    return 'assets/images/tv-icon.png';
  }

  String? extractChannelName(String line) {
    final commaIndex = line.indexOf(',');
    if (commaIndex < 0 || commaIndex == line.length - 1) return null;
    return line.substring(commaIndex + 1).trim();
  }

  String? extractLogoUrl(String line) {
    final match = RegExp(r'tvg-logo="([^"]+)"', caseSensitive: false)
        .firstMatch(line);
    final logo = match?.group(1);
    return logo != null && isValidUrl(logo) ? logo : null;
  }

  bool isValidUrl(String url) {
    return url.startsWith('https') || url.startsWith('http');
  }

  List<Channel> filterChannels(String query) {
    filteredChannels = channels
        .where((channel) =>
            channel.name.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return filteredChannels;
  }
}

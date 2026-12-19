import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/channel.dart';
import '../model/stream_source.dart';
import '../provider/channels_provider.dart';
import 'player.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  static const _favoritesKey = 'india_tv_favorites_v1';
  static const _recentKey = 'india_tv_recent_v1';
  static const _customPlaylistsKey = 'openstream_tv_custom_playlists_v1';
  static const _accent = Color(0xFF46D7B2);

  final ChannelsProvider _provider = ChannelsProvider();
  final TextEditingController _searchController = TextEditingController();

  SharedPreferences? _preferences;
  List<StreamSource> _sources = [];
  List<Channel> _channels = [];
  List<Channel> _favorites = [];
  List<Channel> _recent = [];
  List<StreamSource> _customPlaylists = [];
  StreamSource? _selectedSource;
  String _query = '';
  String? _loadError;
  bool _loadingSources = true;
  bool _loadingChannels = false;
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      _preferences = await SharedPreferences.getInstance();
      _favorites = _decodeChannels(_preferences?.getString(_favoritesKey));
      _recent = _decodeChannels(_preferences?.getString(_recentKey));
      _customPlaylists = _decodeCustomPlaylists(
        _preferences?.getString(_customPlaylistsKey),
      );
    } catch (_) {
      // Playlist browsing and playback remain available without local storage.
    }

    try {
      final sources = await _provider.fetchStreamSources();
      if (!mounted) return;
      setState(() {
        _sources = sources;
        _loadingSources = false;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingSources = false;
        _loadError = 'Could not load playlists. Check your connection and try again.';
      });
    }
  }

  List<Channel> _decodeChannels(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final values = jsonDecode(raw) as List<dynamic>;
      return values.map((value) {
        final item = value as Map<String, dynamic>;
        return Channel(
          name: item['name'] as String? ?? 'Unknown channel',
          logoUrl: item['logoUrl'] as String? ?? '',
          streamUrl: item['streamUrl'] as String? ?? '',
        );
      }).where((channel) => channel.streamUrl.isNotEmpty).toList();
    } catch (_) {
      return [];
    }
  }

  String _encodeChannels(List<Channel> channels) {
    return jsonEncode(channels.map((channel) => {
      'name': channel.name,
      'logoUrl': channel.logoUrl,
      'streamUrl': channel.streamUrl,
    }).toList());
  }

  List<StreamSource> _decodeCustomPlaylists(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final values = jsonDecode(raw) as List<dynamic>;
      return values.map((value) {
        final item = value as Map<String, dynamic>;
        return StreamSource(
          name: item['name'] as String? ?? 'My playlist',
          streamUrl: item['streamUrl'] as String? ?? '',
          localPath: item['localPath'] as String?,
          isCustom: true,
        );
      }).where((source) =>
          source.streamUrl.isNotEmpty || source.localPath != null).toList();
    } catch (_) {
      return [];
    }
  }

  String _encodeCustomPlaylists(List<StreamSource> playlists) {
    return jsonEncode(playlists.map((source) => {
      'name': source.name,
      'streamUrl': source.streamUrl,
      'localPath': source.localPath,
    }).toList());
  }

  Future<void> _saveCustomPlaylist(StreamSource source) async {
    final prefs = _preferences ?? await SharedPreferences.getInstance();
    _preferences = prefs;
    final duplicate = _customPlaylists.any((item) =>
        (source.streamUrl.isNotEmpty && item.streamUrl == source.streamUrl) ||
        (source.localPath != null && item.localPath == source.localPath));
    if (duplicate) {
      throw Exception('This playlist has already been added.');
    }
    setState(() => _customPlaylists.insert(0, source));
    await prefs.setString(
      _customPlaylistsKey,
      _encodeCustomPlaylists(_customPlaylists),
    );
  }

  Future<String> _storePlaylistFile(String name, List<int> bytes) async {
    final appDirectory = await getApplicationDocumentsDirectory();
    final playlistDirectory = Directory('${appDirectory.path}/playlists');
    await playlistDirectory.create(recursive: true);
    final safeName = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final savedName = safeName.isEmpty ? 'playlist.m3u' : safeName;
    final file = File(
      '${playlistDirectory.path}/${DateTime.now().millisecondsSinceEpoch}_${savedName}',
    );
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<void> _showAddPlaylistDialog() async {
    final nameController = TextEditingController();
    final urlController = TextEditingController();
    PlatformFile? selectedFile;
    bool saving = false;
    String? errorMessage;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add a playlist'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Stream your own M3U or M3U8 playlist from a URL or a local file.',
                    style: TextStyle(color: Colors.white70, height: 1.4),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Playlist name (optional)',
                      prefixIcon: Icon(Icons.label_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: urlController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'M3U playlist URL',
                      hintText: 'https://example.com/playlist.m3u',
                      prefixIcon: Icon(Icons.link_rounded),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'OR',
                          style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: saving ? null : () async {
                        try {
                          final result = await FilePicker.platform.pickFiles(
                            type: FileType.custom,
                            allowedExtensions: ['m3u', 'm3u8'],
                            allowMultiple: false,
                            withData: true,
                          );
                          if (result != null && result.files.isNotEmpty) {
                            setDialogState(() {
                              selectedFile = result.files.single;
                              errorMessage = null;
                            });
                          }
                        } catch (_) {
                          setDialogState(() {
                            errorMessage = 'The file picker could not open. You can still add a playlist using its URL.';
                          });
                        }
                      },
                      icon: const Icon(Icons.folder_open_rounded),
                      label: Text(
                        selectedFile == null
                            ? 'Choose a local .m3u file'
                            : selectedFile!.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (selectedFile != null) ...[
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: saving ? null : () => setDialogState(() => selectedFile = null),
                      icon: const Icon(Icons.close_rounded, size: 16),
                      label: const Text('Remove selected file'),
                    ),
                  ],
                  if (errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMessage!,
                      style: const TextStyle(color: Color(0xFFFF8B9A), fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: saving ? null : () async {
                setDialogState(() {
                  saving = true;
                  errorMessage = null;
                });
                try {
                  if (selectedFile != null) {
                    final picked = selectedFile!;
                    final bytes = picked.bytes ??
                        (picked.path != null
                            ? await File(picked.path!).readAsBytes()
                            : null);
                    if (bytes == null || bytes.isEmpty) {
                      throw FormatException('The selected file could not be read.');
                    }
                    final text = utf8.decode(bytes, allowMalformed: true);
                    final channels = _provider.parseM3UText(text);
                    if (channels.isEmpty) {
                      throw FormatException('No playable channels were found in this M3U file.');
                    }
                    final name = nameController.text.trim().isEmpty
                        ? picked.name
                        : nameController.text.trim();
                    final savedPath = await _storePlaylistFile(picked.name, bytes);
                    await _saveCustomPlaylist(StreamSource(
                      name: name,
                      streamUrl: '',
                      localPath: savedPath,
                      isCustom: true,
                    ));
                    if (!mounted) return;
                    Navigator.pop(dialogContext);
                    _showMessage('Added ' + name + ' with ' + channels.length.toString() + ' channels.');
                  } else {
                    final url = urlController.text.trim();
                    final uri = Uri.tryParse(url);
                    if (uri == null ||
                        (uri.scheme != 'http' && uri.scheme != 'https') ||
                        uri.host.isEmpty) {
                      throw FormatException('Enter a valid HTTP or HTTPS playlist URL, or choose a local file.');
                    }
                    final channels = await _provider.fetchM3UFile(url);
                    if (channels.isEmpty) {
                      throw FormatException('No playable channels were found at this URL.');
                    }
                    final name = nameController.text.trim().isEmpty
                        ? (uri.pathSegments.isNotEmpty ? uri.pathSegments.last : 'My playlist')
                        : nameController.text.trim();
                    await _saveCustomPlaylist(StreamSource(
                      name: name,
                      streamUrl: url,
                      isCustom: true,
                    ));
                    if (!mounted) return;
                    Navigator.pop(dialogContext);
                    _showMessage('Added ' + name + ' with ' + channels.length.toString() + ' channels.');
                  }
                } catch (error) {
                  setDialogState(() {
                    saving = false;
                    errorMessage = error.toString().replaceFirst('Exception: ', '');
                  });
                }
              },
              icon: saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.add_rounded),
              label: Text(saving ? 'Adding...' : 'Add playlist'),
            ),
          ],
        ),
      ),
    );

    nameController.dispose();
    urlController.dispose();
  }

  Future<void> _removeCustomPlaylist(StreamSource source) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove playlist?'),
        content: Text('Remove "' + source.name + '" from Openstream TV?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    if (source.localPath != null) {
      try {
        final file = File(source.localPath!);
        if (await file.exists()) await file.delete();
      } catch (_) {
        // Removing the saved entry should still work if its local file is missing.
      }
    }

    setState(() {
      _customPlaylists.removeWhere((item) =>
          item.localPath == source.localPath &&
          item.streamUrl == source.streamUrl);
      if (_selectedSource == source) {
        _selectedSource = null;
        _channels = [];
      }
    });
    await _preferences?.setString(
      _customPlaylistsKey,
      _encodeCustomPlaylists(_customPlaylists),
    );
  }

  Future<void> _loadChannels(StreamSource source) async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _selectedSource = source;
      _loadingChannels = true;
      _channels = [];
      _query = '';
      _searchController.clear();
    });

    try {
      final result = source.localPath != null
          ? _provider.parseM3UText(await File(source.localPath!).readAsString())
          : await _provider.fetchM3UFile(source.streamUrl);
      if (!mounted) return;
      setState(() {
        _channels = result;
        _loadingChannels = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _selectedSource = null;
        _loadingChannels = false;
      });
      _showMessage('Unable to load this playlist. Try another source.');
    }
  }

  Future<void> _toggleFavorite(Channel channel) async {
    final exists = _favorites.any((item) => item.streamUrl == channel.streamUrl);
    setState(() {
      if (exists) {
        _favorites.removeWhere((item) => item.streamUrl == channel.streamUrl);
      } else {
        _favorites.insert(0, channel);
      }
    });
    await _preferences?.setString(_favoritesKey, _encodeChannels(_favorites));
  }

  Future<void> _openPlayer(Channel channel) async {
    setState(() {
      _recent.removeWhere((item) => item.streamUrl == channel.streamUrl);
      _recent.insert(0, channel);
      if (_recent.length > 8) _recent = _recent.take(8).toList();
    });
    await _preferences?.setString(_recentKey, _encodeChannels(_recent));
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => Player(channel: channel)),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _selectTab(int index) {
    setState(() {
      _selectedTab = index;
      _selectedSource = null;
      _query = '';
      _searchController.clear();
    });
  }

  List<Channel> _filtered(List<Channel> list) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return list;
    return list.where((channel) => channel.name.toLowerCase().contains(query)).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _accent.withOpacity(0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Image.asset(
                  'assets/images/openstream_tv_logo.png',
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 11),
            const Text('OPENSTREAM TV', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2)),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 18, top: 14, bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _accent.withOpacity(0.12),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Row(
              children: [
                Icon(Icons.circle, color: _accent, size: 7),
                SizedBox(width: 6),
                Text('LIVE', style: TextStyle(color: _accent, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1)),
              ],
            ),
          ),
        ],
      ),
      body: MediaQuery.sizeOf(context).width >= 840
          ? Row(
              children: [
                NavigationRail(
                  backgroundColor: const Color(0xFF111827),
                  selectedIndex: _selectedTab,
                  onDestinationSelected: _selectTab,
                  labelType: NavigationRailLabelType.all,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.explore_outlined),
                      selectedIcon: Icon(Icons.explore),
                      label: Text('Explore'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.favorite_border),
                      selectedIcon: Icon(Icons.favorite),
                      label: Text('Favorites'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.playlist_add_rounded),
                      selectedIcon: Icon(Icons.playlist_add_check_rounded),
                      label: Text('Playlists'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: FocusTraversalGroup(child: _buildBody())),
              ],
            )
          : _buildBody(),
      bottomNavigationBar: MediaQuery.sizeOf(context).width >= 840
          ? null
          : NavigationBar(
              selectedIndex: _selectedTab,
              onDestinationSelected: _selectTab,
              destinations: const [
                NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Explore'),
                NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: 'Favorites'),
                NavigationDestination(icon: Icon(Icons.playlist_add_rounded), selectedIcon: Icon(Icons.playlist_add_check_rounded), label: 'Playlists'),
              ],
            ),
    );
  }

  Widget _buildBody() {
    if (_loadingSources && _selectedTab == 0) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null && _sources.isEmpty && _selectedTab == 0) {
      return _emptyState(
        icon: Icons.wifi_off_rounded,
        title: 'You seem to be offline',
        message: _loadError!,
        action: 'Try again',
        onAction: () {
          setState(() {
            _loadingSources = true;
            _loadError = null;
          });
          _loadInitialData();
        },
      );
    }
    if (_selectedSource != null) {
      return _buildChannelPage(
        _channels,
        _displaySourceName(_selectedSource!),
        _channels.length.toString() + ' channels',
        showBack: true,
      );
    }
    if (_selectedTab == 1) {
      return _buildChannelPage(_favorites, 'Your favorites', 'The channels you have saved');
    }
    if (_selectedTab == 2) return _buildCustomPlaylistsPage();
    return _buildExplorePage();
  }

  String _displaySourceName(StreamSource source) {
    if (source.name.trim().toLowerCase() == 'indian tv') return 'Live TV';
    return source.name;
  }

  Widget _buildCustomPlaylistsPage() {
    final isTv = MediaQuery.sizeOf(context).width >= 840;
    return Padding(
      padding: EdgeInsets.fromLTRB(isTv ? 32 : 20, 18, isTv ? 32 : 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'My playlists',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add an M3U URL or import a playlist file from your device.',
                      style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 12),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _showAddPlaylistDialog,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add playlist'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Expanded(
            child: _customPlaylists.isEmpty
                ? _emptyState(
                    icon: Icons.playlist_add_rounded,
                    title: 'No custom playlists yet',
                    message: 'Add a playlist URL or select a local .m3u or .m3u8 file to get started.',
                    action: 'Add playlist',
                    onAction: _showAddPlaylistDialog,
                  )
                : ListView.separated(
                    itemCount: _customPlaylists.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final source = _customPlaylists[index];
                      final isLocal = source.localPath != null;
                      final subtitle = isLocal
                          ? 'Local M3U file'
                          : (Uri.tryParse(source.streamUrl)?.host ?? 'M3U URL');
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          autofocus: index == 0,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          leading: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: _accent.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              isLocal ? Icons.folder_rounded : Icons.link_rounded,
                              color: _accent,
                            ),
                          ),
                          title: Text(
                            source.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11),
                          ),
                          trailing: IconButton(
                            tooltip: 'Remove playlist',
                            onPressed: () => _removeCustomPlaylist(source),
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.white54),
                          ),
                          onTap: () => _loadChannels(source),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildExplorePage() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth > 900 ? 36.0 : 20.0;
        final columns = constraints.maxWidth > 900 ? 4 : constraints.maxWidth > 580 ? 3 : 2;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(padding, 16, padding, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _heroBanner(),
                  const SizedBox(height: 28),
                  _sectionHeading('Browse playlists', 'Choose a collection to get started'),
                  const SizedBox(height: 14),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _sources.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: constraints.maxWidth > 580 ? 1.8 : 1.45,
                    ),
                    itemBuilder: (context, index) => _sourceCard(_sources[index]),
                  ),
                  if (_recent.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    _sectionHeading('Pick up where you left off', 'Recently watched'),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 100,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _recent.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final channel = _recent[index];
                          return SizedBox(
                            width: 220,
                            child: Card(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () => _openPlayer(channel),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      _channelLogo(channel),
                                      const SizedBox(width: 10),
                                      Expanded(child: Text(channel.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                                      const Icon(Icons.play_circle_fill_rounded, color: _accent),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _heroBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF173B3B), Color(0xFF142336), Color(0xFF111827)],
        ),
        border: Border.all(color: _accent.withOpacity(0.16)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('LIGHTWEIGHT IPTV PLAYER', style: TextStyle(color: Color(0xFF75E6C9), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.6)),
                const SizedBox(height: 12),
                Text(
                  'Stream your M3U playlist or the built-in playlist for free',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.07),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: const Icon(Icons.connected_tv_rounded, size: 42, color: Color(0xFF75E6C9)),
          ),
        ],
      ),
    );
  }

  Widget _sourceCard(StreamSource source) {
    final name = source.name.toLowerCase();
    final icon = name.contains('sport')
        ? Icons.sports_soccer_rounded
        : name.contains('news')
            ? Icons.newspaper_rounded
            : name.contains('movie') || name.contains('film')
                ? Icons.movie_rounded
                : name.contains('music')
                    ? Icons.music_note_rounded
                    : Icons.live_tv_rounded;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _loadChannels(source),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: _accent.withOpacity(0.12), borderRadius: BorderRadius.circular(13)),
                child: Icon(icon, color: _accent, size: 22),
              ),
              Row(
                children: [
                  Expanded(child: Text(_displaySourceName(source), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                  const Icon(Icons.arrow_forward_rounded, color: Colors.white54, size: 17),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChannelPage(List<Channel> channels, String title, String subtitle, {bool showBack = false}) {
    if (_loadingChannels) return const Center(child: CircularProgressIndicator());
    final visible = _filtered(channels);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
          child: Row(
            children: [
              if (showBack) ...[
                IconButton.filledTonal(
                  onPressed: () => setState(() {
                    _selectedSource = null;
                    _query = '';
                    _searchController.clear();
                  }),
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: 'Back to playlists',
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                    Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.5))),
                  ],
                ),
              ),
              if (showBack)
                IconButton(
                  onPressed: () => _loadChannels(_selectedSource!),
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: 'Refresh playlist',
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: _selectedTab == 1 ? 'Find a favorite...' : 'Search channels...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty ? null : IconButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? _emptyState(
                  icon: _selectedTab == 1 ? Icons.favorite_border_rounded : Icons.tv_off_rounded,
                  title: channels.isEmpty ? (_selectedTab == 1 ? 'Nothing saved yet' : 'No channels available') : 'No channels found',
                  message: channels.isEmpty ? 'Save a channel with the heart icon and it will appear here.' : 'Try a different channel name.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
                  itemCount: visible.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => _channelCard(visible[index]),
                ),
        ),
      ],
    );
  }

  Widget _channelCard(Channel channel) {
    final favorite = _favorites.any((item) => item.streamUrl == channel.streamUrl);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openPlayer(channel),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 9, 5, 9),
          child: Row(
            children: [
              _channelLogo(channel),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(channel.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 5),
                    const Row(
                      children: [
                        Icon(Icons.circle, color: _accent, size: 6),
                        SizedBox(width: 5),
                        Text('LIVE', style: TextStyle(color: _accent, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1)),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => _toggleFavorite(channel),
                icon: Icon(
                  favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: favorite ? const Color(0xFFFF6B81) : Colors.white38,
                ),
                tooltip: favorite ? 'Remove favorite' : 'Add favorite',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _channelLogo(Channel channel) {
    Widget image;
    if (channel.logoUrl.startsWith('http')) {
      image = Image.network(
        channel.logoUrl,
        width: 48,
        height: 48,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _logoFallback(),
      );
    } else {
      image = Image.asset(
        channel.logoUrl.isEmpty ? 'assets/images/tv-icon.png' : channel.logoUrl,
        width: 48,
        height: 48,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _logoFallback(),
      );
    }
    return Container(
      width: 48,
      height: 48,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(13),
      ),
      child: image,
    );
  }

  Widget _logoFallback() {
    return const Icon(Icons.live_tv_rounded, color: Colors.white54, size: 28);
  }

  Widget _sectionHeading(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.48))),
      ],
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String message,
    String? action,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.06), shape: BoxShape.circle),
              child: Icon(icon, size: 30, color: _accent),
            ),
            const SizedBox(height: 18),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withOpacity(0.52), fontSize: 13, height: 1.4)),
            if (action != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton(onPressed: onAction, child: Text(action)),
            ],
          ],
        ),
      ),
    );
  }
}

class StreamSource {
  final String name;
  final String streamUrl;
  final String? localPath;
  final bool isCustom;

  StreamSource({
    required this.name,
    required this.streamUrl,
    this.localPath,
    this.isCustom = false,
  });
}

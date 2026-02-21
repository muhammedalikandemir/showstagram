class HighlightItem {
  const HighlightItem({
    required this.title,
    this.imageAsset,
    this.isAdd = false,
  });

  final String title;
  final String? imageAsset;
  final bool isAdd;
}

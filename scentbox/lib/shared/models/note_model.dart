/// A note as it appears inside a perfume's pyramid (layer + note data combined).
class PerfumeNoteModel {
  final String id;
  final String name;
  final String slug;
  final String? category;
  final String layer; // 'top' | 'middle' | 'base'

  const PerfumeNoteModel({
    required this.id,
    required this.name,
    required this.slug,
    this.category,
    required this.layer,
  });

  factory PerfumeNoteModel.fromJson(Map<String, dynamic> json) {
    final note = json['notes'] as Map<String, dynamic>;
    return PerfumeNoteModel(
      id: note['id'] as String,
      name: note['name'] as String,
      slug: note['slug'] as String,
      category: note['category'] as String?,
      layer: json['layer'] as String,
    );
  }
}

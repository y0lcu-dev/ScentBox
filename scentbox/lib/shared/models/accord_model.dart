/// An accord as it appears inside a perfume's accord list (strength + accord data).
class PerfumeAccordModel {
  final String id;
  final String name;
  final String slug;
  final String? color; // hex e.g. '#8B5CF6'
  final double strength; // 0–100

  const PerfumeAccordModel({
    required this.id,
    required this.name,
    required this.slug,
    this.color,
    this.strength = 0,
  });

  factory PerfumeAccordModel.fromJson(Map<String, dynamic> json) {
    final accord = json['accords'] as Map<String, dynamic>;
    return PerfumeAccordModel(
      id: accord['id'] as String,
      name: accord['name'] as String,
      slug: accord['slug'] as String,
      color: accord['color'] as String?,
      strength: (json['strength'] as num?)?.toDouble() ?? 0,
    );
  }
}

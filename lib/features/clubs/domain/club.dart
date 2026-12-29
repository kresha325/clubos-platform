class Club {
  const Club({
    required this.id,
    required this.name,
    required this.slug,
    this.description,
    this.logoUrl,
    this.websitePublished = false,
  });

  final String id;
  final String name;
  final String slug;
  final String? description;
  final String? logoUrl;
  final bool websitePublished;

  factory Club.fromMap(String id, Map<String, dynamic> data) {
    return Club(
      id: id,
      name: data['name'] as String? ?? '',
      slug: data['slug'] as String? ?? '',
      description: data['description'] as String?,
      logoUrl: data['logoUrl'] as String?,
      websitePublished: data['websitePublished'] as bool? ?? false,
    );
  }
}

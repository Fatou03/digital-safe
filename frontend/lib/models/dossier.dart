class Dossier {
  final String id;
  final String nom;
  final String? parentId;
  final String ownerId;
  final DateTime dateCreation;
  final String? organisationId;

  Dossier({
    required this.id,
    required this.nom,
    this.parentId,
    required this.ownerId,
    required this.dateCreation,
    this.organisationId,
  });

  factory Dossier.fromJson(Map<String, dynamic> json) {
    return Dossier(
      id: json['id']?.toString() ?? '',
      nom: json['nom']?.toString() ?? 'Sans nom',
      parentId: json['parentId']?.toString(),
      ownerId: json['ownerId']?.toString() ?? '',
      dateCreation: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : (json['dateCreation'] != null
              ? DateTime.parse(json['dateCreation'].toString())
              : DateTime.now()),
      organisationId: json['organisationId']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nom': nom,
      'parentId': parentId,
      'ownerId': ownerId,
      'createdAt': dateCreation.toIso8601String(),
      'organisationId': organisationId,
    };
  }
}

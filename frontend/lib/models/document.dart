class Document {
  final String id;
  final String nom;
  /// Fourni par l’API (ex. application/pdf) — utile au visionneur intégré.
  final String? mimeType;
  final String nature;
  /// Présent si [nature] == AUTRE (libellé libre).
  final String? natureLibelle;
  final String status;
  final int taille;
  final String pathMinio;
  final String ownerId;
  final String? dossierId;
  final DateTime dateCreation;
  final String signature;
  final String? metadataChiffrees;
  final String organisationId;
  final String encryptedDEK;
  final String ivDEK;
  final String ivFile;
  final String macDEK;
  final String macFile;
  final String senderPublicKey;
  
  /// Permissions - si l'utilisateur peut télécharger ce document
  final bool canDownload;
  
  /// Permissions - si l'utilisateur peut voir ce document
  final bool canView;
  
  /// Niveau de permission explicite (READ, WRITE, DOWNLOAD, etc.)
  final String? permissionLevel;

  Document({
    required this.id,
    required this.nom,
    this.mimeType,
    required this.nature,
    this.natureLibelle,
    required this.status,
    required this.taille,
    required this.pathMinio,
    required this.ownerId,
    this.dossierId,
    required this.dateCreation,
    required this.signature,
    this.metadataChiffrees,
    required this.organisationId,
    required this.encryptedDEK,
    required this.ivDEK,
    required this.ivFile,
    required this.macDEK,
    required this.macFile,
    required this.senderPublicKey,
    this.canDownload = true,
    this.canView = true,
    this.permissionLevel,
  });

  factory Document.fromJson(Map<String, dynamic> json) {
    return Document(
      id: json['id']?.toString() ?? '',
      nom: json['nom']?.toString() ?? 'Sans nom',
      mimeType: json['mimeType']?.toString(),
      nature: json['nature']?.toString() ?? 'AUTRE',
      natureLibelle: json['natureLibelle']?.toString(),
      status: json['status']?.toString() ?? 'ACTIVE',
      taille: (json['taille'] as num?)?.toInt() ?? 0,
      pathMinio: json['cheminMinio']?.toString() ?? json['pathMinio']?.toString() ?? '',
      ownerId: json['ownerId']?.toString() ?? '',
      dossierId: json['dossierId']?.toString(),
      dateCreation: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : (json['dateCreation'] != null
              ? DateTime.parse(json['dateCreation'].toString())
              : DateTime.now()),
      signature: json['signature']?.toString() ?? '',
      metadataChiffrees: json['metadataChiffrees']?.toString(),
      organisationId: json['organisationId']?.toString() ?? '',
      encryptedDEK: json['encryptedDEK']?.toString() ?? '',
      ivDEK: json['ivDEK']?.toString() ?? '',
      ivFile: json['ivFile']?.toString() ?? '',
      macDEK: json['macDEK']?.toString() ?? '',
      macFile: json['macFile']?.toString() ?? '',
      senderPublicKey: json['senderPublicKey']?.toString() ?? '',
      canDownload: json['canDownload'] as bool? ?? true,
      canView: json['canView'] as bool? ?? true,
      permissionLevel: json['permissionLevel']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nom': nom,
      'mimeType': mimeType,
      'nature': nature,
      'natureLibelle': natureLibelle,
      'status': status,
      'taille': taille,
      'cheminMinio': pathMinio,
      'ownerId': ownerId,
      'dossierId': dossierId,
      'createdAt': dateCreation.toIso8601String(),
      'signature': signature,
      'metadataChiffrees': metadataChiffrees,
      'organisationId': organisationId,
      'encryptedDEK': encryptedDEK,
      'ivDEK': ivDEK,
      'ivFile': ivFile,
      'macDEK': macDEK,
      'macFile': macFile,
      'senderPublicKey': senderPublicKey,
      'canDownload': canDownload,
      'canView': canView,
      if (permissionLevel != null) 'permissionLevel': permissionLevel,
    };
  }
}

class Discussion {
  final String id;
  final String organisationId;
  final String titre;
  final String createurId;
  final DateTime dateCreation;
  final bool actif;

  Discussion({
    required this.id,
    required this.organisationId,
    required this.titre,
    required this.createurId,
    required this.dateCreation,
    required this.actif,
  });

  factory Discussion.fromJson(Map<String, dynamic> json) {
    return Discussion(
      id: json['id'] as String,
      organisationId: json['organisationId'] as String,
      titre: json['titre'] as String,
      createurId: json['createurId'] as String,
      dateCreation: DateTime.parse(json['dateCreation'] as String),
      actif: json['actif'] as bool,
    );
  }
}

class Message {
  final String id;
  final String discussionId;
  final String utilisateurId;
  final String contenuChiffre;
  final String nonce;
  final String tagMac;
  final String signatureEd25519;
  final DateTime dateCreation;

  Message({
    required this.id,
    required this.discussionId,
    required this.utilisateurId,
    required this.contenuChiffre,
    required this.nonce,
    required this.tagMac,
    required this.signatureEd25519,
    required this.dateCreation,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: json['id'] as String,
      discussionId: json['discussionId'] as String,
      utilisateurId: json['utilisateurId'] as String,
      contenuChiffre: json['contenuChiffre'] as String,
      nonce: json['nonce'] as String,
      tagMac: json['tagMac'] as String,
      signatureEd25519: json['signatureEd25519'] as String,
      dateCreation: DateTime.parse(json['dateCreation'] as String),
    );
  }
}

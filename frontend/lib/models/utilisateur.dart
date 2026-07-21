class Utilisateur {
  final String id;
  final String email;
  final String nom;
  final String prenom;
  final String? publicKey;
  final String typeCompte;

  Utilisateur({
    required this.id,
    required this.email,
    required this.nom,
    required this.prenom,
    this.publicKey,
    required this.typeCompte,
  });

  factory Utilisateur.fromJson(Map<String, dynamic> json) {
    return Utilisateur(
      id: json['id'],
      email: json['email'],
      nom: json['nom'],
      prenom: json['prenom'],
      publicKey: json['publicKey'],
      typeCompte: json['typeCompte'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'nom': nom,
      'prenom': prenom,
      'publicKey': publicKey,
      'typeCompte': typeCompte,
    };
  }
}

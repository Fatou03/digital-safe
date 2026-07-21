enum TypeCompte {
  individual,
  organization;

  String get apiValue => switch (this) {
        TypeCompte.individual => 'INDIVIDUAL',
        TypeCompte.organization => 'ORGANIZATION',
      };

  String get label => switch (this) {
        TypeCompte.individual => 'Individuel',
        TypeCompte.organization => 'Organisation',
      };
}

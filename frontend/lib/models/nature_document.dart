/// Cohérent avec l'enum backend `NatureDocument`.
class NatureDocumentOption {
  final String apiValue;
  final String label;
  final String description;

  const NatureDocumentOption({
    required this.apiValue,
    required this.label,
    required this.description,
  });

  static const List<NatureDocumentOption> all = [
    NatureDocumentOption(
      apiValue: 'CARTE_IDENTITE',
      label: "Pièce d'identité",
      description: 'CNI, passeport, titre de séjour…',
    ),
    NatureDocumentOption(
      apiValue: 'CONTRAT',
      label: 'Contrat',
      description: 'Contrats, avenants, mandats…',
    ),
    NatureDocumentOption(
      apiValue: 'FACTURE',
      label: 'Facture',
      description: 'Factures, devis',
    ),
    NatureDocumentOption(
      apiValue: 'DIPLOME',
      label: 'Diplôme / attestation',
      description: 'Certificats, formations',
    ),
    NatureDocumentOption(
      apiValue: 'RELEVE_BANCAIRE',
      label: 'Relevé bancaire',
      description: 'RIB, relevés',
    ),
    NatureDocumentOption(
      apiValue: 'CERTIFICAT_MEDICAL',
      label: 'Certificat médical',
      description: 'Documents de santé sensibles',
    ),
    NatureDocumentOption(
      apiValue: 'AUTRE',
      label: 'Autre',
      description: 'Autre document classé',
    ),
  ];

  static String labelForApi(String? apiValue, [String? natureLibelle]) {
    if (apiValue == null || apiValue.isEmpty) return 'Document';
    if (apiValue == 'AUTRE' &&
        natureLibelle != null &&
        natureLibelle.trim().isNotEmpty) {
      return natureLibelle.trim();
    }
    for (final o in all) {
      if (o.apiValue == apiValue) return o.label;
    }
    return apiValue;
  }
}

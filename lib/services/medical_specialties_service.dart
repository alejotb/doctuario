class MedicalSpecialty {
  final String id;
  final String nameEn;
  final String nameEs;
  final String assetImage;

  const MedicalSpecialty({
    required this.id,
    required this.nameEn,
    required this.nameEs,
    required this.assetImage,
  });

  String getLocalizedName(bool isSpanish) => isSpanish ? nameEs : nameEn;
}

class MedicalSpecialtiesService {
  static const List<MedicalSpecialty> list = [
    MedicalSpecialty(
      id: 'cardiologist',
      nameEn: 'Cardiology',
      nameEs: 'Cardiología',
      assetImage: 'assets/images/heart.png',
    ),
    MedicalSpecialty(
      id: 'neurology',
      nameEn: 'Neurology',
      nameEs: 'Neurología',
      assetImage: 'assets/images/brain_(1).png',
    ),
    MedicalSpecialty(
      id: 'pediatrician',
      nameEn: 'Pediatrics',
      nameEs: 'Pediatría',
      assetImage: 'assets/images/baby-boy_(1).png',
    ),
    MedicalSpecialty(
      id: 'gynecology',
      nameEn: 'Gynecology',
      nameEs: 'Ginecología',
      assetImage: 'assets/images/uterus.png',
    ),
    MedicalSpecialty(
      id: 'orthopedics',
      nameEn: 'Orthopedics',
      nameEs: 'Traumatología',
      assetImage: 'assets/images/bone.png',
    ),
    MedicalSpecialty(
      id: 'gastroenterology',
      nameEn: 'Gastroenterology',
      nameEs: 'Gastroenterología',
      assetImage: 'assets/images/stomach.png',
    ),
    MedicalSpecialty(
      id: 'endocrinology',
      nameEn: 'Endocrinology',
      nameEs: 'Endocrinología',
      assetImage: 'assets/images/thyroid.png',
    ),
    MedicalSpecialty(
      id: 'nephrology',
      nameEn: 'Nephrology',
      nameEs: 'Nefrología',
      assetImage: 'assets/images/Untitled_design_(10).png',
    ),
    MedicalSpecialty(
      id: 'urology',
      nameEn: 'Urology',
      nameEs: 'Urología',
      assetImage: 'assets/images/Untitled_design_(16).png',
    ),
    MedicalSpecialty(
      id: 'hematology',
      nameEn: 'Hematology',
      nameEs: 'Hematología',
      assetImage: 'assets/images/Untitled_design_(11).png',
    ),
    MedicalSpecialty(
      id: 'immunology',
      nameEn: 'Immunology',
      nameEs: 'Inmunología',
      assetImage: 'assets/images/Untitled_design_(12).png',
    ),
    MedicalSpecialty(
      id: 'dermatology',
      nameEn: 'Dermatology',
      nameEs: 'Dermatología',
      assetImage: 'assets/images/Untitled_design_(13).png',
    ),
    MedicalSpecialty(
      id: 'ophthalmology',
      nameEn: 'Ophthalmology',
      nameEs: 'Oftalmología',
      assetImage: 'assets/images/Untitled_design_(14).png',
    ),
    MedicalSpecialty(
      id: 'oncology',
      nameEn: 'Oncology',
      nameEs: 'Oncología',
      assetImage: 'assets/images/Untitled_design_(15).png',
    ),
    MedicalSpecialty(
      id: 'rheumatology',
      nameEn: 'Rheumatology',
      nameEs: 'Reumatología',
      assetImage: 'assets/images/heart.png',
    ),
    MedicalSpecialty(
      id: 'audiology',
      nameEn: 'Audiology',
      nameEs: 'Audiología',
      assetImage: 'assets/images/Untitled_design_(17).png',
    ),
    MedicalSpecialty(
      id: 'pulmonology',
      nameEn: 'Pulmonology',
      nameEs: 'Neumonología',
      assetImage: 'assets/images/Untitled_design_(18).png',
    ),
    MedicalSpecialty(
      id: 'dentistry',
      nameEn: 'Dentistry',
      nameEs: 'Odontología',
      assetImage: 'assets/images/Untitled_design_(19).png',
    ),
  ];

  static const Map<String, String> _extraEsToEn = {
    'medicina general': 'General Medicine',
    'medicina interna': 'Internal Medicine',
    'cirugia general': 'General Surgery',
    'ginecologia y obstetricia': 'Gynecology & Obstetrics',
    'obstetricia': 'Obstetrics',
    'psicologia': 'Psychology',
    'psiquiatria': 'Psychiatry',
    'otorrinolaringologia': 'Otolaryngology (ENT)',
    'nutricion': 'Nutrition',
    'nutricion y dietetica': 'Nutrition & Dietetics',
    'fisioterapia': 'Physiotherapy',
    'anestesiologia': 'Anesthesiology',
    'radiologia': 'Radiology',
    'medicina familiar': 'Family Medicine',
    'geriatria': 'Geriatrics',
    'infectologia': 'Infectious Disease',
    'alergologia': 'Allergology',
    'cirugia plastica': 'Plastic Surgery',
    'neurocirugia': 'Neurosurgery',
    'neumologia': 'Pulmonology',
    'traumatologia y ortopedia': 'Traumatology & Orthopedics',
    'cardiologia clinica': 'Clinical Cardiology',
    'medicina estetica': 'Aesthetic Medicine',
  };

  static String _fold(String s) => s
      .trim()
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ñ', 'n');

  /// Traduce una especialidad (o lista separada por ' · ' / ',') al idioma activo.
  static String localizeSpecialtyName(String raw, bool isSpanish) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || isSpanish) return trimmed;
    final parts = trimmed.split(RegExp(r'\s*(?:·|,|/|\|)\s*'));
    final mapped = parts.map((part) {
      final norm = _fold(part);
      for (final sp in list) {
        if (_fold(sp.nameEs) == norm || _fold(sp.nameEn) == norm) {
          return sp.nameEn;
        }
      }
      if (_extraEsToEn.containsKey(norm)) return _extraEsToEn[norm]!;
      return part;
    }).toList();
    return mapped.join(' · ');
  }
}

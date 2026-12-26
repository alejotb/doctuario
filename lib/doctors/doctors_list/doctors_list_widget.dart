import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/services/i18n_service.dart';
import '/services/doctors_service.dart';
import '/services/specialties_service.dart';
import '/services/venezuela_locations.dart';
import '/components/skeleton_shimmer.dart';
import '/index.dart';
import 'package:flutter/material.dart';
import 'doctors_list_model.dart';
export 'doctors_list_model.dart';

class DoctorsListWidget extends StatefulWidget {
  const DoctorsListWidget({super.key});

  static String routeName = 'DoctorsList';
  static String routePath = '/doctorsList';

  /// Búsqueda inicial opcional enviada desde el buscador principal de HomeWidget.
  static String? pendingSearchQuery;

  @override
  State<DoctorsListWidget> createState() => _DoctorsListWidgetState();
}

class _DoctorsListWidgetState extends State<DoctorsListWidget> {
  late DoctorsListModel _model;
  final scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedSpecialty;
  String? _selectedCity;

  late Future<List<DoctorItem>> _doctorsFuture;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => DoctorsListModel());
    final initial = DoctorsListWidget.pendingSearchQuery;
    if (initial != null && initial.isNotEmpty) {
      _searchQuery = initial;
      _searchController.text = initial;
      DoctorsListWidget.pendingSearchQuery = null;
    }
    _doctorsFuture = DoctorsService.instance.getDoctors();
    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    _model.dispose();
    super.dispose();
  }

  void _openDoctorProfile(DoctorItem doctor) {
    context.pushNamed(
      DoctorPublicProfileWidget.routeName,
      queryParameters: {
        'alias': serializeParam(doctor.alias, ParamType.String),
        'nombreDoctor': serializeParam(doctor.name, ParamType.String),
        'especialidadDoctor': serializeParam(doctor.specialty, ParamType.String),
        'fotoUrlDoctor': serializeParam(doctor.photoUrl, ParamType.String),
      }.withoutNulls,
    );
  }

  void _openBookAppointment(DoctorItem doctor) {
    context.pushNamed(
      RequestAppointmentWidget.routeName,
      queryParameters: {
        'alias': serializeParam(doctor.alias, ParamType.String),
        'nombreDoctor': serializeParam(doctor.name, ParamType.String),
        'especialidadDoctor': serializeParam(doctor.specialty, ParamType.String),
      }.withoutNulls,
    );
  }

  Widget _buildDoctorCard(BuildContext context, DoctorItem doctor, bool isEs) {
    final theme = FlutterFlowTheme.of(context);
    final parsed = SpecialtiesService.parseEspecialidadesCompuestas(doctor.specialty);
    final mainSpec = parsed.especialidades.isNotEmpty ? parsed.especialidades.join(' • ') : doctor.specialty;
    final subSpecs = parsed.subespecialidades.values.expand((e) => e).toList();
    final locationLabel = [
      if (doctor.clinics != null && doctor.clinics!.trim().isNotEmpty) doctor.clinics!.trim(),
      if (doctor.city != null && doctor.city!.trim().isNotEmpty) doctor.city!.trim(),
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: theme.borderColor, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => _openDoctorProfile(doctor),
            borderRadius: BorderRadius.circular(8.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10.0),
                  child: Container(
                    width: 88.0,
                    height: 104.0,
                    color: theme.surfaceVariant,
                    child: doctor.photoUrl != null && doctor.photoUrl!.isNotEmpty
                        ? Image.network(
                            doctor.photoUrl!,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            errorBuilder: (_, __, ___) => Center(
                              child: Icon(Icons.person_outline_rounded, size: 40.0, color: theme.secondaryText),
                            ),
                          )
                        : Center(
                            child: Icon(Icons.person_outline_rounded, size: 40.0, color: theme.secondaryText),
                          ),
                  ),
                ),
                const SizedBox(width: 14.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                        decoration: BoxDecoration(
                          color: theme.successContainer,
                          borderRadius: BorderRadius.circular(9999.0),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified_rounded, size: 12.0, color: theme.onSuccessContainer),
                            const SizedBox(width: 4.0),
                            Text(
                              isEs ? (doctor.gender == 'Femenino' ? 'Verificada' : 'Verificado') : 'Verified',
                              style: theme.labelSm.copyWith(fontSize: 11.0, color: theme.onSuccessContainer),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6.0),
                      Text(
                        doctor.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.titleMd,
                      ),
                      const SizedBox(height: 2.0),
                      Text(
                        mainSpec,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.labelLg.copyWith(fontSize: 13.0, color: theme.primary),
                      ),
                      if (subSpecs.isNotEmpty) ...[
                        const SizedBox(height: 5.0),
                        Wrap(
                          spacing: 6.0,
                          runSpacing: 4.0,
                          children: subSpecs.take(3).map((sub) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                              decoration: BoxDecoration(
                                color: theme.surfaceVariant,
                                borderRadius: BorderRadius.circular(6.0),
                              ),
                              child: Text(
                                sub,
                                style: theme.labelSm.copyWith(fontSize: 11.0, color: theme.secondaryText),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                      if (locationLabel.isNotEmpty) ...[
                        const SizedBox(height: 6.0),
                        Row(
                          children: [
                            Icon(Icons.apartment_rounded, size: 14.0, color: theme.secondaryText),
                            const SizedBox(width: 5.0),
                            Expanded(
                              child: Text(
                                locationLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.bodySm,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14.0),
          Divider(height: 1.0, color: theme.borderColor),
          const SizedBox(height: 12.0),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 38.0,
                  child: OutlinedButton(
                    onPressed: () => _openDoctorProfile(doctor),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.primaryText,
                      side: BorderSide(color: theme.borderColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                    ),
                    child: Text(
                      isEs ? 'Ver perfil' : 'View profile',
                      style: theme.labelLg.copyWith(fontSize: 13.0),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10.0),
              Expanded(
                child: SizedBox(
                  height: 38.0,
                  child: ElevatedButton(
                    onPressed: () => _openBookAppointment(doctor),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.onPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                    ),
                    child: Text(
                      isEs ? 'Agendar cita' : 'Book appointment',
                      style: theme.labelLg.copyWith(color: theme.onPrimary, fontSize: 13.0),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEs = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: theme.primaryBackground,
        body: SafeArea(
          top: false,
          child: FutureBuilder<List<DoctorItem>>(
            future: _doctorsFuture,
            builder: (context, snapshot) {
              final allDoctors = snapshot.data ?? [];

              // Extraer especialidades y ciudades reales presentes en la base de datos
              final specialtiesSet = <String>{};
              final citiesSet = <String>{};
              for (final d in allDoctors) {
                final parsed = SpecialtiesService.parseEspecialidadesCompuestas(d.specialty);
                if (parsed.especialidades.isNotEmpty) {
                  specialtiesSet.addAll(parsed.especialidades);
                } else if (d.specialty.trim().isNotEmpty) {
                  specialtiesSet.add(d.specialty.trim());
                }
                final cityRaw = (d.city ?? '').trim();
                if (cityRaw.isNotEmpty && cityRaw.toLowerCase() != 'venezuela') {
                  citiesSet.add(cityRaw.split(',').first.trim());
                }
              }
              final specialtiesList = specialtiesSet.toList()..sort();
              final citiesList = citiesSet.toList()..sort();

              var doctors = allDoctors;
              if (_selectedSpecialty != null && _selectedSpecialty!.isNotEmpty) {
                final sNorm = VenezuelaLocations.normalize(_selectedSpecialty!);
                doctors = doctors
                    .where((d) => VenezuelaLocations.normalize(d.specialty).contains(sNorm))
                    .toList();
              }
              if (_selectedCity != null && _selectedCity!.isNotEmpty) {
                final cNorm = VenezuelaLocations.normalize(_selectedCity!);
                doctors = doctors
                    .where((d) => VenezuelaLocations.normalize(d.city ?? '').contains(cNorm))
                    .toList();
              }
              if (_searchQuery.trim().isNotEmpty) {
                final q = VenezuelaLocations.normalize(_searchQuery);
                doctors = doctors
                    .where((d) =>
                        VenezuelaLocations.normalize(d.name).contains(q) ||
                        VenezuelaLocations.normalize(d.specialty).contains(q) ||
                        (d.city != null && VenezuelaLocations.normalize(d.city!).contains(q)) ||
                        (d.clinics != null && VenezuelaLocations.normalize(d.clinics!).contains(q)))
                    .toList();
              }

              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? 24.0 : 16.0,
                  vertical: isDesktop ? 32.0 : 20.0,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header + Available count pill
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12.0,
                          runSpacing: 8.0,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEs ? 'Directorio Médico' : 'Medical Directory',
                                  style: isDesktop ? theme.displayLg : theme.displayLgMobile,
                                ),
                                const SizedBox(height: 4.0),
                                Text(
                                  isEs
                                      ? 'Encuentra especialistas por nombre, especialidad o ubicación'
                                      : 'Find specialists by name, specialty, or location',
                                  style: theme.bodyMd.copyWith(color: theme.secondaryText),
                                ),
                              ],
                            ),
                            if (snapshot.connectionState != ConnectionState.waiting)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                                decoration: BoxDecoration(
                                  color: theme.primaryContainer,
                                  borderRadius: BorderRadius.circular(9999.0),
                                ),
                                child: Text(
                                  isEs
                                      ? '${doctors.length} ${doctors.length == 1 ? "especialista disponible" : "especialistas disponibles"}'
                                      : '${doctors.length} ${doctors.length == 1 ? "specialist available" : "specialists available"}',
                                  style: theme.labelMd.copyWith(
                                    color: theme.onPrimaryContainer,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 20.0),

                        // Filter Box
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16.0),
                          decoration: BoxDecoration(
                            color: theme.cardSurface,
                            borderRadius: BorderRadius.circular(12.0),
                            border: Border.all(color: theme.borderColor),
                          ),
                          child: Column(
                            children: [
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final wideFilters = constraints.maxWidth >= 720;
                                  final searchInput = SizedBox(
                                    height: 44.0,
                                    child: TextField(
                                      controller: _searchController,
                                      onChanged: (val) => safeSetState(() => _searchQuery = val),
                                      style: theme.bodyMd,
                                      decoration: InputDecoration(
                                        hintText: isEs
                                            ? 'Buscar por médico, especialidad o clínica...'
                                            : 'Search by doctor, specialty, or clinic...',
                                        hintStyle: theme.bodyMd.copyWith(color: theme.secondaryText),
                                        prefixIcon: Icon(Icons.search_rounded, size: 19.0, color: theme.secondaryText),
                                        suffixIcon: _searchQuery.isNotEmpty
                                            ? IconButton(
                                                icon: Icon(Icons.close_rounded, size: 18.0, color: theme.secondaryText),
                                                onPressed: () {
                                                  _searchController.clear();
                                                  safeSetState(() => _searchQuery = '');
                                                },
                                              )
                                            : null,
                                        filled: true,
                                        fillColor: theme.primaryBackground,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8.0),
                                          borderSide: BorderSide(color: theme.borderColor),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8.0),
                                          borderSide: BorderSide(color: theme.borderColor),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8.0),
                                          borderSide: BorderSide(color: theme.primary, width: 1.5),
                                        ),
                                      ),
                                    ),
                                  );

                                  final specDropdown = SizedBox(
                                    height: 44.0,
                                    child: DropdownButtonFormField<String>(
                                      initialValue: specialtiesList.contains(_selectedSpecialty) ? _selectedSpecialty : null,
                                      isExpanded: true,
                                      dropdownColor: theme.cardSurface,
                                      style: theme.bodyMd,
                                      decoration: InputDecoration(
                                        filled: true,
                                        fillColor: theme.primaryBackground,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8.0),
                                          borderSide: BorderSide(color: theme.borderColor),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8.0),
                                          borderSide: BorderSide(color: theme.borderColor),
                                        ),
                                      ),
                                      hint: Text(
                                        isEs ? 'Todas las especialidades' : 'All specialties',
                                        style: theme.bodyMd.copyWith(color: theme.secondaryText),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      items: [
                                        DropdownMenuItem<String>(
                                          value: '',
                                          child: Text(isEs ? 'Todas las especialidades' : 'All specialties'),
                                        ),
                                        ...specialtiesList.map((s) => DropdownMenuItem<String>(
                                              value: s,
                                              child: Text(s, overflow: TextOverflow.ellipsis),
                                            )),
                                      ],
                                      onChanged: (val) => safeSetState(() => _selectedSpecialty = (val == null || val.isEmpty) ? null : val),
                                    ),
                                  );

                                  final cityDropdown = SizedBox(
                                    height: 44.0,
                                    child: DropdownButtonFormField<String>(
                                      initialValue: citiesList.contains(_selectedCity) ? _selectedCity : null,
                                      isExpanded: true,
                                      dropdownColor: theme.cardSurface,
                                      style: theme.bodyMd,
                                      decoration: InputDecoration(
                                        filled: true,
                                        fillColor: theme.primaryBackground,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8.0),
                                          borderSide: BorderSide(color: theme.borderColor),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8.0),
                                          borderSide: BorderSide(color: theme.borderColor),
                                        ),
                                      ),
                                      hint: Text(
                                        isEs ? 'Todas las ciudades' : 'All cities',
                                        style: theme.bodyMd.copyWith(color: theme.secondaryText),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      items: [
                                        DropdownMenuItem<String>(
                                          value: '',
                                          child: Text(isEs ? 'Todas las ciudades' : 'All cities'),
                                        ),
                                        ...citiesList.map((c) => DropdownMenuItem<String>(
                                              value: c,
                                              child: Text(c, overflow: TextOverflow.ellipsis),
                                            )),
                                      ],
                                      onChanged: (val) => safeSetState(() => _selectedCity = (val == null || val.isEmpty) ? null : val),
                                    ),
                                  );

                                  if (wideFilters) {
                                    return Row(
                                      children: [
                                        Expanded(flex: 5, child: searchInput),
                                        const SizedBox(width: 12.0),
                                        Expanded(flex: 3, child: specDropdown),
                                        const SizedBox(width: 12.0),
                                        Expanded(flex: 3, child: cityDropdown),
                                      ],
                                    );
                                  }

                                  return Column(
                                    children: [
                                      searchInput,
                                      const SizedBox(height: 10.0),
                                      Row(
                                        children: [
                                          Expanded(child: specDropdown),
                                          const SizedBox(width: 10.0),
                                          Expanded(child: cityDropdown),
                                        ],
                                      ),
                                    ],
                                  );
                                },
                              ),
                              if (_selectedSpecialty != null || _selectedCity != null || _searchQuery.isNotEmpty) ...[
                                const SizedBox(height: 10.0),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () {
                                      _searchController.clear();
                                      safeSetState(() {
                                        _searchQuery = '';
                                        _selectedSpecialty = null;
                                        _selectedCity = null;
                                      });
                                    },
                                    icon: Icon(Icons.filter_alt_off_outlined, size: 16.0, color: theme.primary),
                                    label: Text(
                                      isEs ? 'Limpiar filtros' : 'Clear filters',
                                      style: theme.labelMd.copyWith(color: theme.primary),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 24.0),

                        // Directory Grid (2-col balanced desktop / stacked mobile)
                        if (snapshot.connectionState == ConnectionState.waiting)
                          SkeletonDoctorCard.list(count: 6)
                        else if (doctors.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 48.0, horizontal: 20.0),
                            decoration: BoxDecoration(
                              color: theme.cardSurface,
                              borderRadius: BorderRadius.circular(12.0),
                              border: Border.all(color: theme.borderColor),
                            ),
                            child: Column(
                              children: [
                                Icon(Icons.search_off_rounded, size: 40.0, color: theme.secondaryText),
                                const SizedBox(height: 12.0),
                                Text(
                                  isEs
                                      ? 'No se encontraron especialistas con los filtros aplicados.'
                                      : 'No specialists found matching your filters.',
                                  textAlign: TextAlign.center,
                                  style: theme.bodyMd.copyWith(color: theme.secondaryText),
                                ),
                              ],
                            ),
                          )
                        else if (screenWidth >= 820)
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final cardWidth = (constraints.maxWidth - 20.0) / 2;
                              return Wrap(
                                spacing: 20.0,
                                runSpacing: 20.0,
                                children: doctors
                                    .map((doc) => SizedBox(
                                          width: cardWidth,
                                          child: _buildDoctorCard(context, doc, isEs),
                                        ))
                                    .toList(),
                              );
                            },
                          )
                        else
                          Column(
                            children: doctors
                                .map((doc) => Padding(
                                      padding: const EdgeInsets.only(bottom: 14.0),
                                      child: _buildDoctorCard(context, doc, isEs),
                                    ))
                                .toList(),
                          ),
                        const SizedBox(height: 24.0),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/services/i18n_service.dart';
import '/services/doctors_service.dart';
import '/services/patient_location_service.dart';
import '/services/venezuela_locations.dart';
import '/components/skeleton_shimmer.dart';
import '/index.dart';
import 'package:flutter/material.dart';
import 'top_doctors_model.dart';
export 'top_doctors_model.dart';

typedef DoctorsNearWidget = TopDoctorsWidget;

class TopDoctorsWidget extends StatefulWidget {
  const TopDoctorsWidget({super.key});

  static String routeName = 'DoctorsNear';
  static String routePath = '/doctorsNear';

  @override
  State<TopDoctorsWidget> createState() => _TopDoctorsWidgetState();
}

class _TopDoctorsWidgetState extends State<TopDoctorsWidget> {
  late TopDoctorsModel _model;
  final scaffoldKey = GlobalKey<ScaffoldState>();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => TopDoctorsModel());
    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  String _cleanCityName(DoctorItem doctor) {
    final raw = (doctor.city ?? '').trim();
    if (raw.isEmpty || raw.toLowerCase() == 'venezuela') {
      return I18nService.instance.isSpanish ? 'Otras ubicaciones' : 'Other locations';
    }
    return raw.split(',').first.trim();
  }

  Widget _buildCompactDoctorCard(BuildContext context, DoctorItem doctor) {
    final isSpanish = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    final locationLabel = [
      if (doctor.clinics != null && doctor.clinics!.trim().isNotEmpty) doctor.clinics!.trim(),
      if (doctor.city != null && doctor.city!.trim().isNotEmpty) doctor.city!.trim(),
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: theme.borderColor, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8.0),
            onTap: () {
              context.pushNamed(
                DoctorPublicProfileWidget.routeName,
                queryParameters: {
                  'alias': serializeParam(doctor.alias, ParamType.String),
                  'nombreDoctor': serializeParam(doctor.name, ParamType.String),
                  'especialidadDoctor': serializeParam(doctor.specialty, ParamType.String),
                  'fotoUrlDoctor': serializeParam(doctor.photoUrl, ParamType.String),
                }.withoutNulls,
              );
            },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10.0),
                  child: Container(
                    width: 72.0,
                    height: 82.0,
                    color: theme.surfaceVariant,
                    child: doctor.photoUrl != null && doctor.photoUrl!.isNotEmpty
                        ? Image.network(
                            doctor.photoUrl!,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            errorBuilder: (_, __, ___) => Center(
                              child: Icon(Icons.person_outline_rounded, size: 34.0, color: theme.secondaryText),
                            ),
                          )
                        : Center(
                            child: Icon(Icons.person_outline_rounded, size: 34.0, color: theme.secondaryText),
                          ),
                  ),
                ),
                const SizedBox(width: 12.0),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctor.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.titleMd.copyWith(fontSize: 15.0),
                      ),
                      const SizedBox(height: 2.0),
                      Text(
                        doctor.specialty,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.labelLg.copyWith(fontSize: 12.5, color: theme.primary),
                      ),
                      if (locationLabel.isNotEmpty) ...[
                        const SizedBox(height: 4.0),
                        Row(
                          children: [
                            Icon(Icons.apartment_rounded, size: 13.0, color: theme.secondaryText),
                            const SizedBox(width: 4.0),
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
          const SizedBox(height: 12.0),
          Divider(height: 1.0, color: theme.borderColor),
          const SizedBox(height: 10.0),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 34.0,
                  child: OutlinedButton(
                    onPressed: () {
                      context.pushNamed(
                        DoctorPublicProfileWidget.routeName,
                        queryParameters: {
                          'alias': serializeParam(doctor.alias, ParamType.String),
                          'nombreDoctor': serializeParam(doctor.name, ParamType.String),
                          'especialidadDoctor': serializeParam(doctor.specialty, ParamType.String),
                          'fotoUrlDoctor': serializeParam(doctor.photoUrl, ParamType.String),
                        }.withoutNulls,
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.primaryText,
                      side: BorderSide(color: theme.borderColor),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                    ),
                    child: Text(isSpanish ? 'Ver perfil' : 'Profile', style: theme.labelMd.copyWith(color: theme.primaryText)),
                  ),
                ),
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: SizedBox(
                  height: 34.0,
                  child: ElevatedButton(
                    onPressed: () {
                      context.pushNamed(
                        RequestAppointmentWidget.routeName,
                        queryParameters: {
                          'alias': serializeParam(doctor.alias, ParamType.String),
                          'nombreDoctor': serializeParam(doctor.name, ParamType.String),
                          'especialidadDoctor': serializeParam(doctor.specialty, ParamType.String),
                        }.withoutNulls,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.onPrimary,
                      elevation: 0,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                    ),
                    child: Text(isSpanish ? 'Agendar cita' : 'Book', style: theme.labelMd.copyWith(color: theme.onPrimary)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<MapEntry<String, List<DoctorItem>>> _groupDoctorsByCity(
    List<DoctorItem> doctors,
    String userCity,
  ) {
    final Map<String, List<DoctorItem>> grouped = {};
    final List<String> cityOrder = [];
    final userCityNorm = VenezuelaLocations.normalize(userCity);
    final isEs = I18nService.instance.isSpanish;

    for (final doc in doctors) {
      final rawCity = _cleanCityName(doc);
      final isUserCity = userCityNorm.isNotEmpty &&
          VenezuelaLocations.normalize(rawCity).contains(userCityNorm);
      final headerTitle = isUserCity
          ? (isEs ? 'En tu ciudad ($rawCity)' : 'In your city ($rawCity)')
          : rawCity;

      if (!grouped.containsKey(headerTitle)) {
        grouped[headerTitle] = [];
        cityOrder.add(headerTitle);
      }
      grouped[headerTitle]!.add(doc);
    }

    return cityOrder.map((k) => MapEntry(k, grouped[k]!)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isSpanish = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;

    return ValueListenableBuilder<String>(
      valueListenable: PatientLocationService.instance.currentLocationNotifier,
      builder: (context, currentLocation, _) {
        final cityOnly = PatientLocationService.instance.currentCityOnly;

        return GestureDetector(
          onTap: () {
            FocusScope.of(context).unfocus();
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: Scaffold(
            key: scaffoldKey,
            backgroundColor: theme.primaryBackground,
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(60),
              child: Container(
                decoration: BoxDecoration(
                  color: theme.cardSurface,
                  border: Border(bottom: BorderSide(color: theme.borderColor)),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 12),
                        child: Row(
                          children: [
                            IconButton(
                              icon: Icon(Icons.arrow_back_rounded, color: theme.primaryText),
                              onPressed: () {
                                if (Navigator.of(context).canPop()) {
                                  context.safePop();
                                } else {
                                  context.goNamed(HomeWidget.routeName);
                                }
                              },
                            ),
                            Expanded(
                              child: Text(
                                isSpanish ? 'Doctores cerca de ti' : 'Doctors near you',
                                style: theme.headlineMd,
                              ),
                            ),
                            InkWell(
                              onTap: () => PatientLocationService.instance.mostrarSelectorUbicacion(context),
                              borderRadius: BorderRadius.circular(9999),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: theme.surfaceVariant,
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.location_on_outlined, size: 15, color: theme.primary),
                                    const SizedBox(width: 4),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 130),
                                      child: Text(
                                        cityOnly,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.labelMd.copyWith(color: theme.primaryText),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.edit_outlined, size: 13, color: theme.secondaryText),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            body: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 24.0 : 16.0,
                      vertical: 20.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 44.0,
                          child: TextField(
                            onChanged: (val) => safeSetState(() => _searchQuery = val),
                            style: theme.bodyMd,
                            decoration: InputDecoration(
                              hintText: isSpanish
                                  ? 'Buscar doctor, especialidad o ciudad...'
                                  : 'Search doctor, specialty, or city...',
                              hintStyle: theme.bodyMd.copyWith(color: theme.secondaryText),
                              prefixIcon: Icon(Icons.search_rounded, size: 19, color: theme.secondaryText),
                              filled: true,
                              fillColor: theme.cardSurface,
                              contentPadding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 12.0),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.0),
                                borderSide: BorderSide(color: theme.borderColor),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.0),
                                borderSide: BorderSide(color: theme.borderColor),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18.0),
                        Expanded(
                          child: FutureBuilder<List<DoctorItem>>(
                            future: DoctorsService.instance.getDoctors(
                              filterCity: currentLocation,
                              randomizeRotation: true,
                            ),
                            builder: (context, snapshot) {
                              if (snapshot.connectionState == ConnectionState.waiting) {
                                return SkeletonDoctorCard.list(count: 5);
                              }

                              var doctors = snapshot.data ?? [];
                              if (_searchQuery.trim().isNotEmpty) {
                                final q = VenezuelaLocations.normalize(_searchQuery);
                                doctors = doctors.where((d) =>
                                    VenezuelaLocations.normalize(d.name).contains(q) ||
                                    VenezuelaLocations.normalize(d.specialty).contains(q) ||
                                    VenezuelaLocations.normalize(d.city ?? '').contains(q) ||
                                    VenezuelaLocations.normalize(d.clinics ?? '').contains(q)).toList();
                              }

                              if (doctors.isEmpty) {
                                return Center(
                                  child: Text(
                                    isSpanish
                                        ? 'No se encontraron doctores registrados.'
                                        : 'No doctors found.',
                                    style: theme.bodyMd.copyWith(color: theme.secondaryText),
                                  ),
                                );
                              }

                              final citySections = _groupDoctorsByCity(doctors, cityOnly);

                              return LayoutBuilder(
                                builder: (context, constraints) {
                                  final columns = constraints.maxWidth > 1050
                                      ? 3
                                      : (constraints.maxWidth > 650 ? 2 : 1);
                                  const spacing = 16.0;
                                  final cardWidth = columns == 1
                                      ? constraints.maxWidth
                                      : (constraints.maxWidth - (spacing * (columns - 1))) / columns;

                                  return ListView.builder(
                                    itemCount: citySections.length,
                                    itemBuilder: (context, secIdx) {
                                      final section = citySections[secIdx];
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 24.0),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.only(bottom: 12.0),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                                    decoration: BoxDecoration(
                                                      color: theme.primaryContainer,
                                                      borderRadius: BorderRadius.circular(9999),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        Icon(Icons.location_on_outlined, size: 14, color: theme.onPrimaryContainer),
                                                        const SizedBox(width: 5),
                                                        Text(
                                                          section.key,
                                                          style: theme.labelMd.copyWith(color: theme.onPrimaryContainer),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    '(${section.value.length})',
                                                    style: theme.labelMd.copyWith(
                                                      color: theme.secondaryText,
                                                      fontFeatures: const [FontFeature.tabularFigures()],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Wrap(
                                              spacing: spacing,
                                              runSpacing: spacing,
                                              children: section.value.map((doc) {
                                                return SizedBox(
                                                  width: cardWidth,
                                                  child: _buildCompactDoctorCard(context, doc),
                                                );
                                              }).toList(),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

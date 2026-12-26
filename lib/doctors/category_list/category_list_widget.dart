import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/services/i18n_service.dart';
import '/services/doctors_service.dart';
import '/services/patient_location_service.dart';
import '/services/specialties_service.dart';
import '/services/venezuela_locations.dart';
import '/components/skeleton_shimmer.dart';
import '/index.dart';
import 'package:flutter/material.dart';
import 'category_list_model.dart';
export 'category_list_model.dart';

class CategoryListWidget extends StatefulWidget {
  final String? specialty;

  const CategoryListWidget({
    super.key,
    this.specialty,
  });

  static String routeName = 'CategoryList';
  static String routePath = '/categoryList';

  @override
  State<CategoryListWidget> createState() => _CategoryListWidgetState();
}

class _CategoryListWidgetState extends State<CategoryListWidget> {
  late CategoryListModel _model;
  final scaffoldKey = GlobalKey<ScaffoldState>();

  String _searchQuery = '';
  String? _selectedSubspecialty;
  bool _onlyMyCity = true;
  List<DoctorItem> _allDoctors = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => CategoryListModel());
    _loadDoctors();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Future<void> _loadDoctors() async {
    setState(() => _isLoading = true);
    try {
      final docs = await DoctorsService.instance.getDoctors(
        filterSpecialty: widget.specialty,
      );
      if (mounted) {
        setState(() {
          _allDoctors = docs;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<String> _extractSubspecialties() {
    final Set<String> subs = {};
    if (widget.specialty != null && widget.specialty!.trim().isNotEmpty) {
      subs.addAll(SpecialtiesService.getSugerenciasSubespecialidad(widget.specialty));
    }
    for (final doc in _allDoctors) {
      final parsed = SpecialtiesService.parseEspecialidadesCompuestas(doc.specialty);
      for (final list in parsed.subespecialidades.values) {
        subs.addAll(list);
      }
    }
    return subs.toList();
  }

  List<DoctorItem> _getFilteredDoctors(String currentLocation) {
    final currentCityNorm = VenezuelaLocations.normalize(currentLocation.split(',').first.trim());
    final queryNorm = VenezuelaLocations.normalize(_searchQuery);
    final subNorm = _selectedSubspecialty != null ? VenezuelaLocations.normalize(_selectedSubspecialty!) : null;

    var list = _allDoctors.where((doc) {
      if (subNorm != null && subNorm.isNotEmpty) {
        final specNorm = VenezuelaLocations.normalize(doc.specialty);
        final bioNorm = VenezuelaLocations.normalize(doc.biography ?? '');
        if (!specNorm.contains(subNorm) && !bioNorm.contains(subNorm)) {
          return false;
        }
      }
      if (queryNorm.isNotEmpty) {
        final matchName = VenezuelaLocations.normalize(doc.name).contains(queryNorm);
        final matchSpec = VenezuelaLocations.normalize(doc.specialty).contains(queryNorm);
        final matchCity = VenezuelaLocations.normalize(doc.city ?? '').contains(queryNorm);
        final matchClinic = VenezuelaLocations.normalize(doc.clinics ?? '').contains(queryNorm);
        if (!matchName && !matchSpec && !matchCity && !matchClinic) {
          return false;
        }
      }
      if (_onlyMyCity && currentCityNorm.isNotEmpty && !currentCityNorm.contains('venezuela')) {
        final docCityNorm = VenezuelaLocations.normalize(doc.city ?? '');
        if (!docCityNorm.contains(currentCityNorm)) {
          return false;
        }
      }
      return true;
    }).toList();

    if (list.isEmpty && _onlyMyCity && _allDoctors.isNotEmpty && _searchQuery.isEmpty && _selectedSubspecialty == null) {
      list = List<DoctorItem>.from(_allDoctors);
    }

    if (currentCityNorm.isNotEmpty) {
      final sameCity = list.where((d) => VenezuelaLocations.normalize(d.city ?? '').contains(currentCityNorm)).toList();
      final otherCity = list.where((d) => !VenezuelaLocations.normalize(d.city ?? '').contains(currentCityNorm)).toList();
      return [...sameCity, ...otherCity];
    }
    return list;
  }

  Widget _buildDoctorTile(BuildContext context, DoctorItem doctor) {
    final isSpanish = context.isEs;
    final theme = FlutterFlowTheme.of(context);
    final parsed = SpecialtiesService.parseEspecialidadesCompuestas(doctor.specialty);
    final allDocSubs = parsed.subespecialidades.values.expand((e) => e).toList();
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10.0),
                  child: Container(
                    width: 84.0,
                    height: 98.0,
                    color: theme.surfaceVariant,
                    child: doctor.photoUrl != null && doctor.photoUrl!.isNotEmpty
                        ? Image.network(
                            doctor.photoUrl!,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            errorBuilder: (_, __, ___) => Center(
                              child: Icon(Icons.person_outline_rounded, size: 38.0, color: theme.secondaryText),
                            ),
                          )
                        : Center(
                            child: Icon(Icons.person_outline_rounded, size: 38.0, color: theme.secondaryText),
                          ),
                  ),
                ),
                const SizedBox(width: 14.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctor.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.titleMd,
                      ),
                      const SizedBox(height: 2.0),
                      Text(
                        parsed.especialidades.isNotEmpty
                            ? parsed.especialidades.join(' • ')
                            : doctor.specialty,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.labelLg.copyWith(fontSize: 13.0, color: theme.primary),
                      ),
                      if (allDocSubs.isNotEmpty) ...[
                        const SizedBox(height: 5.0),
                        Wrap(
                          spacing: 6.0,
                          runSpacing: 4.0,
                          children: allDocSubs.take(3).map((sub) {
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
                            Icon(Icons.apartment_rounded, size: 13.5, color: theme.secondaryText),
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
                  height: 36.0,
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
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                    ),
                    child: Text(isSpanish ? 'Ver perfil' : 'View profile', style: theme.labelMd.copyWith(color: theme.primaryText)),
                  ),
                ),
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: SizedBox(
                  height: 36.0,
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
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                    ),
                    child: Text(
                      isSpanish ? 'Agendar cita' : 'Book',
                      style: theme.labelMd.copyWith(color: theme.onPrimary),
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
    final isSpanish = context.isEs;
    final theme = FlutterFlowTheme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;
    final subspecialties = _extractSubspecialties();
    final titleText = (widget.specialty != null && widget.specialty!.trim().isNotEmpty)
        ? widget.specialty!
        : (isSpanish ? 'Especialistas' : 'Specialists');

    return ValueListenableBuilder<String>(
      valueListenable: PatientLocationService.instance.currentLocationNotifier,
      builder: (context, currentLocation, _) {
        final cityOnly = PatientLocationService.instance.currentCityOnly;
        final filteredDoctors = _getFilteredDoctors(currentLocation);
        final hasDoctorsInMyCity = _allDoctors.any((d) =>
            VenezuelaLocations.normalize(d.city ?? '')
                .contains(VenezuelaLocations.normalize(cityOnly)));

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
                                titleText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
                                    Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: theme.secondaryText),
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
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 44.0,
                                child: TextField(
                                  onChanged: (val) => safeSetState(() => _searchQuery = val),
                                  style: theme.bodyMd,
                                  decoration: InputDecoration(
                                    hintText: isSpanish
                                        ? 'Buscar médico o subespecialidad...'
                                        : 'Search doctor or subspecialty...',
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
                            ),
                            const SizedBox(width: 10.0),
                            FilterChip(
                              label: Text(
                                _onlyMyCity && hasDoctorsInMyCity
                                    ? cityOnly
                                    : (isSpanish ? 'Todas las ciudades' : 'All cities'),
                                style: theme.labelMd.copyWith(
                                  color: (_onlyMyCity && hasDoctorsInMyCity) ? theme.onPrimary : theme.primaryText,
                                ),
                              ),
                              selected: _onlyMyCity && hasDoctorsInMyCity,
                              selectedColor: theme.primary,
                              checkmarkColor: theme.onPrimary,
                              backgroundColor: theme.cardSurface,
                              side: BorderSide(color: theme.borderColor),
                              onSelected: (val) => safeSetState(() => _onlyMyCity = val),
                            ),
                          ],
                        ),
                        if (subspecialties.isNotEmpty) ...[
                          const SizedBox(height: 12.0),
                          SizedBox(
                            height: 36.0,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(right: 6.0),
                                  child: ChoiceChip(
                                    label: Text(
                                      isSpanish ? 'Todas' : 'All',
                                      style: theme.labelMd.copyWith(
                                        color: _selectedSubspecialty == null ? theme.onPrimary : theme.primaryText,
                                      ),
                                    ),
                                    selected: _selectedSubspecialty == null,
                                    selectedColor: theme.primary,
                                    backgroundColor: theme.cardSurface,
                                    side: BorderSide(color: theme.borderColor),
                                    onSelected: (_) => safeSetState(() => _selectedSubspecialty = null),
                                  ),
                                ),
                                ...subspecialties.map((sub) {
                                  final isSel = _selectedSubspecialty == sub;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6.0),
                                    child: ChoiceChip(
                                      label: Text(
                                        sub,
                                        style: theme.labelMd.copyWith(
                                          color: isSel ? theme.onPrimary : theme.primaryText,
                                        ),
                                      ),
                                      selected: isSel,
                                      selectedColor: theme.primary,
                                      backgroundColor: theme.cardSurface,
                                      side: BorderSide(color: theme.borderColor),
                                      onSelected: (selected) => safeSetState(() {
                                        _selectedSubspecialty = selected ? sub : null;
                                      }),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16.0),
                        Expanded(
                          child: _isLoading
                              ? SkeletonDoctorCard.list(count: 4)
                              : filteredDoctors.isEmpty
                                  ? Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.person_search_rounded, size: 44, color: theme.secondaryText),
                                          const SizedBox(height: 10),
                                          Text(
                                            isSpanish
                                                ? 'No se encontraron especialistas con estos filtros.'
                                                : 'No specialists found with these filters.',
                                            textAlign: TextAlign.center,
                                            style: theme.bodyMd.copyWith(color: theme.secondaryText),
                                          ),
                                          if (_onlyMyCity || _selectedSubspecialty != null) ...[
                                            const SizedBox(height: 10),
                                            TextButton.icon(
                                              onPressed: () => safeSetState(() {
                                                _onlyMyCity = false;
                                                _selectedSubspecialty = null;
                                                _searchQuery = '';
                                              }),
                                              icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
                                              label: Text(isSpanish ? 'Ver en todas las ciudades' : 'View in all cities'),
                                            ),
                                          ],
                                        ],
                                      ),
                                    )
                                  : LayoutBuilder(
                                      builder: (context, constraints) {
                                        if (constraints.maxWidth >= 780) {
                                          final w = (constraints.maxWidth - 20.0) / 2;
                                          return SingleChildScrollView(
                                            child: Wrap(
                                              spacing: 20.0,
                                              runSpacing: 16.0,
                                              children: filteredDoctors
                                                  .map((doc) => SizedBox(width: w, child: _buildDoctorTile(context, doc)))
                                                  .toList(),
                                            ),
                                          );
                                        }
                                        return ListView.separated(
                                          itemCount: filteredDoctors.length,
                                          separatorBuilder: (_, __) => const SizedBox(height: 12.0),
                                          itemBuilder: (context, index) => _buildDoctorTile(context, filteredDoctors[index]),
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

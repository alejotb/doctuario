import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/services/i18n_service.dart';
import '/services/patient_location_service.dart';
import '/services/doctors_service.dart';
import '/services/medical_specialties_service.dart';
import '/services/citas_service.dart';
import '/index.dart';
import 'package:flutter/material.dart';
import 'home_model.dart';
export 'home_model.dart';

class HomeWidget extends StatefulWidget {
  const HomeWidget({super.key});

  static String routeName = 'Home';
  static String routePath = '/home';

  @override
  State<HomeWidget> createState() => _HomeWidgetState();
}

class _HomeWidgetState extends State<HomeWidget> {
  late HomeModel _model;
  final scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _heroSearchController = TextEditingController();
  final ScrollController _specialtiesScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => HomeModel());
    PatientLocationService.instance.currentLocationNotifier.addListener(_onLocationChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  void _onLocationChanged() {
    if (mounted) safeSetState(() {});
  }

  @override
  void dispose() {
    PatientLocationService.instance.currentLocationNotifier.removeListener(_onLocationChanged);
    _heroSearchController.dispose();
    _specialtiesScrollController.dispose();
    _model.dispose();
    super.dispose();
  }

  void _submitHeroSearch() {
    final q = _heroSearchController.text.trim();
    DoctorsListWidget.pendingSearchQuery = q.isNotEmpty ? q : null;
    context.pushNamed(DoctorsListWidget.routeName);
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

  Widget _buildHeroSearchCard(BuildContext context, bool isDesktop, bool isEs) {
    final theme = FlutterFlowTheme.of(context);
    final currentLocation = PatientLocationService.instance.currentLocation;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isDesktop ? 24.0 : 18.0),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: theme.borderColor, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isDesktop) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
              decoration: BoxDecoration(
                color: theme.secondaryContainer,
                borderRadius: BorderRadius.circular(9999.0),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_outlined, size: 14.0, color: theme.onSecondaryContainer),
                  const SizedBox(width: 5.0),
                  Text(
                    isEs ? 'Red médica verificada' : 'Verified medical network',
                    style: theme.labelSm.copyWith(color: theme.onSecondaryContainer),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10.0),
          ],
          Text(
            isEs
                ? 'Encuentra especialistas verificados cerca de ti'
                : 'Find verified specialists near you',
            style: isDesktop ? theme.displayLg : theme.displayLgMobile,
          ),
          const SizedBox(height: 16.0),
          if (isDesktop)
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44.0,
                    child: TextField(
                      controller: _heroSearchController,
                      onSubmitted: (_) => _submitHeroSearch(),
                      style: theme.bodyMd,
                      decoration: InputDecoration(
                        hintText: isEs
                            ? 'Buscar médicos por especialidad, nombre o síntoma...'
                            : 'Search doctors by specialty, name, or symptom...',
                        hintStyle: theme.bodyMd.copyWith(color: theme.secondaryText),
                        prefixIcon: Icon(Icons.search_rounded, size: 19.0, color: theme.secondaryText),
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
                  ),
                ),
                const SizedBox(width: 12.0),
                InkWell(
                  onTap: () => PatientLocationService.instance.mostrarSelectorUbicacion(context),
                  borderRadius: BorderRadius.circular(8.0),
                  child: Container(
                    width: 240.0,
                    height: 44.0,
                    padding: const EdgeInsets.symmetric(horizontal: 12.0),
                    decoration: BoxDecoration(
                      color: theme.primaryBackground,
                      borderRadius: BorderRadius.circular(8.0),
                      border: Border.all(color: theme.borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.location_on_outlined, size: 18.0, color: theme.primary),
                        const SizedBox(width: 8.0),
                        Expanded(
                          child: Text(
                            currentLocation,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.bodyMd,
                          ),
                        ),
                        Icon(Icons.keyboard_arrow_down_rounded, size: 18.0, color: theme.secondaryText),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12.0),
                SizedBox(
                  height: 44.0,
                  child: ElevatedButton(
                    onPressed: _submitHeroSearch,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.onPrimary,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 22.0),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                    ),
                    child: Text(
                      isEs ? 'Buscar especialistas' : 'Search specialists',
                      style: theme.labelLg.copyWith(color: theme.onPrimary),
                    ),
                  ),
                ),
              ],
            )
          else
            Column(
              children: [
                SizedBox(
                  height: 44.0,
                  child: TextField(
                    controller: _heroSearchController,
                    onSubmitted: (_) => _submitHeroSearch(),
                    style: theme.bodyMd,
                    decoration: InputDecoration(
                      hintText: isEs
                          ? 'Especialidad, médico o síntoma...'
                          : 'Specialty, doctor, or symptom...',
                      hintStyle: theme.bodyMd.copyWith(color: theme.secondaryText),
                      prefixIcon: Icon(Icons.search_rounded, size: 19.0, color: theme.secondaryText),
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
                ),
                const SizedBox(height: 10.0),
                SizedBox(
                  width: double.infinity,
                  height: 42.0,
                  child: ElevatedButton(
                    onPressed: _submitHeroSearch,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.onPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                    ),
                    child: Text(
                      isEs ? 'Buscar especialistas' : 'Search specialists',
                      style: theme.labelLg.copyWith(color: theme.onPrimary),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Mantiene los iconos originales de especialidades (MedicalSpecialtiesService.list)
  /// envueltos en la estética circular plana del sistema de diseño Stitch.
  Widget _buildSpecialtiesSection(BuildContext context, bool isDesktop, bool isEs) {
    final theme = FlutterFlowTheme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isEs ? 'Especialidades Médicas' : 'Medical Specialties',
              style: theme.headlineMd,
            ),
            InkWell(
              onTap: () => context.pushNamed(DoctorSpecialitiesWidget.routeName),
              borderRadius: BorderRadius.circular(6.0),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
                child: Text(
                  isEs ? 'Ver todos' : 'See all',
                  style: theme.labelLg.copyWith(color: theme.primary),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16.0),
        Stack(
          alignment: Alignment.centerRight,
          children: [
            SingleChildScrollView(
              controller: _specialtiesScrollController,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(right: 40.0, bottom: 4.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: MedicalSpecialtiesService.list.map((specialty) {
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(end: 20.0),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12.0),
                      onTap: () {
                        context.pushNamed(
                          CategoryListWidget.routeName,
                          queryParameters: {
                            'specialty': serializeParam(specialty.nameEs, ParamType.String),
                          }.withoutNulls,
                        );
                      },
                      child: SizedBox(
                        width: 82.0,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56.0,
                              height: 56.0,
                              decoration: BoxDecoration(
                                color: theme.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: theme.primaryContainer,
                                  width: 2.0,
                                ),
                              ),
                              child: Center(
                                child: Container(
                                  width: 36.0,
                                  height: 36.0,
                                  clipBehavior: Clip.antiAlias,
                                  decoration: const BoxDecoration(shape: BoxShape.circle),
                                  child: Image.asset(
                                    specialty.assetImage,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Icon(
                                      Icons.medical_services_outlined,
                                      color: theme.onPrimary,
                                      size: 22.0,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8.0),
                            Text(
                              specialty.getLocalizedName(isEs),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.labelMd.copyWith(color: theme.primaryText),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            Positioned(
              right: 0,
              top: 12,
              child: Material(
                color: theme.cardSurface,
                shape: CircleBorder(side: BorderSide(color: theme.borderColor)),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    if (_specialtiesScrollController.hasClients) {
                      final next = (_specialtiesScrollController.offset + 280.0)
                          .clamp(0.0, _specialtiesScrollController.position.maxScrollExtent);
                      _specialtiesScrollController.animateTo(
                        next,
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  child: SizedBox(
                    width: 32.0,
                    height: 32.0,
                    child: Icon(Icons.chevron_right_rounded, size: 20.0, color: theme.primaryText),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDesktopDoctorGridCard(BuildContext context, DoctorItem doctor, bool isEs) {
    final theme = FlutterFlowTheme.of(context);
    final locationLabel = [
      if (doctor.clinics != null && doctor.clinics!.trim().isNotEmpty) doctor.clinics!.trim(),
      if (doctor.city != null && doctor.city!.trim().isNotEmpty) doctor.city!.trim(),
    ].join(' · ');

    return Container(
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: theme.borderColor, width: 1.0),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => _openDoctorProfile(doctor),
            child: AspectRatio(
              aspectRatio: 4 / 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: theme.surfaceVariant,
                    child: doctor.photoUrl != null && doctor.photoUrl!.isNotEmpty
                        ? Image.network(
                            doctor.photoUrl!,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            errorBuilder: (_, __, ___) => Center(
                              child: Icon(Icons.person_outline_rounded, size: 56.0, color: theme.secondaryText),
                            ),
                          )
                        : Center(
                            child: Icon(Icons.person_outline_rounded, size: 56.0, color: theme.secondaryText),
                          ),
                  ),
                  Positioned(
                    top: 10.0,
                    left: 10.0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                      decoration: BoxDecoration(
                        color: theme.successContainer,
                        borderRadius: BorderRadius.circular(9999.0),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified_rounded, size: 13.0, color: theme.onSuccessContainer),
                          const SizedBox(width: 4.0),
                          Text(
                            isEs ? (doctor.gender == 'Femenino' ? 'Verificada' : 'Verificado') : 'Verified',
                            style: theme.labelSm.copyWith(
                              fontSize: 11.0,
                              color: theme.onSuccessContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => _openDoctorProfile(doctor),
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
                          doctor.specialty,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.labelLg.copyWith(
                            fontSize: 13.0,
                            color: theme.primary,
                          ),
                        ),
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
                  const Spacer(),
                  Divider(height: 18.0, color: theme.borderColor),
                  SizedBox(
                    width: double.infinity,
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileDoctorCard(BuildContext context, DoctorItem doctor, bool isEs) {
    final theme = FlutterFlowTheme.of(context);
    final locationLabel = [
      if (doctor.clinics != null && doctor.clinics!.trim().isNotEmpty) doctor.clinics!.trim(),
      if (doctor.city != null && doctor.city!.trim().isNotEmpty) doctor.city!.trim(),
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 12.0),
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
            onTap: () => _openDoctorProfile(doctor),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10.0),
                  child: Container(
                    width: 80.0,
                    height: 96.0,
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
                        doctor.specialty,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.labelLg.copyWith(fontSize: 13.0, color: theme.primary),
                      ),
                      if (locationLabel.isNotEmpty) ...[
                        const SizedBox(height: 5.0),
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
          SizedBox(
            width: double.infinity,
            height: 40.0,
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
                style: theme.labelLg.copyWith(color: theme.onPrimary, fontSize: 13.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpcomingScheduleSection(BuildContext context, bool isDesktop, bool isEs) {
    final theme = FlutterFlowTheme.of(context);
    final locale = isEs ? 'es' : 'en';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isEs ? 'Próxima Cita' : 'Upcoming Appointment',
              style: theme.headlineMd,
            ),
            InkWell(
              onTap: () => context.pushNamed(MyAppointmentWidget.routeName),
              borderRadius: BorderRadius.circular(6.0),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
                child: Text(
                  isEs ? 'Ver todas' : 'See all',
                  style: theme.labelLg.copyWith(color: theme.primary),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16.0),
        FutureBuilder<AppointmentItem?>(
          future: CitasService.instance.getUpcomingAppointment(isSpanish: isEs),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Container(
                width: double.infinity,
                height: 108.0,
                decoration: BoxDecoration(
                  color: theme.cardSurface,
                  borderRadius: BorderRadius.circular(12.0),
                  border: Border.all(color: theme.borderColor),
                ),
                alignment: Alignment.center,
                child: CircularProgressIndicator(color: theme.primary, strokeWidth: 2.5),
              );
            }

            final cita = snapshot.data;
            if (cita == null) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20.0),
                decoration: BoxDecoration(
                  color: theme.cardSurface,
                  borderRadius: BorderRadius.circular(12.0),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48.0,
                      height: 48.0,
                      decoration: BoxDecoration(
                        color: theme.primaryContainer,
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                      child: Icon(Icons.calendar_month_outlined, color: theme.onPrimaryContainer, size: 24.0),
                    ),
                    const SizedBox(width: 14.0),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEs ? 'Sin citas programadas' : 'No scheduled appointments',
                            style: theme.titleMd,
                          ),
                          const SizedBox(height: 2.0),
                          Text(
                            isEs
                                ? 'Agenda una consulta con nuestros especialistas verificados.'
                                : 'Book a consultation with our verified specialists.',
                            style: theme.bodySm,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12.0),
                    ElevatedButton(
                      onPressed: () => context.pushNamed(DoctorsListWidget.routeName),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primary,
                        foregroundColor: theme.onPrimary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                      ),
                      child: Text(
                        isEs ? 'Agendar' : 'Book',
                        style: theme.labelLg.copyWith(color: theme.onPrimary, fontSize: 13.0),
                      ),
                    ),
                  ],
                ),
              );
            }

            final st = cita.status.toLowerCase();
            final isConfirmed = st == 'confirmada' || st == 'aceptada';
            final badgeBg = isConfirmed ? theme.successContainer : theme.warningContainer;
            final badgeFg = isConfirmed ? theme.onSuccessContainer : theme.onWarningContainer;
            final badgeLabel = isConfirmed
                ? (isEs ? 'Confirmada' : 'Confirmed')
                : (isEs ? 'Por confirmar' : 'Pending');

            final monthShort = DateFormat('MMM', locale).format(cita.dateTime).toUpperCase();
            final dayNum = cita.dateTime.day.toString();

            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20.0),
              decoration: BoxDecoration(
                color: theme.cardSurface,
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: theme.borderColor),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16.0,
                runSpacing: 16.0,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Stitch 56x56 calendar tile
                      Container(
                        width: 56.0,
                        height: 56.0,
                        decoration: BoxDecoration(
                          color: theme.primaryContainer,
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              monthShort,
                              style: theme.labelSm.copyWith(
                                fontSize: 10.5,
                                color: theme.onPrimaryContainer,
                              ),
                            ),
                            Text(
                              dayNum,
                              style: theme.metricLg.copyWith(
                                fontSize: 20.0,
                                height: 1.1,
                                color: theme.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14.0),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: isDesktop ? 560.0 : 230.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8.0,
                              runSpacing: 4.0,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 3.0),
                                  decoration: BoxDecoration(
                                    color: badgeBg,
                                    borderRadius: BorderRadius.circular(9999.0),
                                  ),
                                  child: Text(
                                    badgeLabel,
                                    style: theme.labelSm.copyWith(fontSize: 11.0, color: badgeFg),
                                  ),
                                ),
                                Text(
                                  '${cita.formattedDate} · ${cita.formattedTime}',
                                  style: theme.bodySm.copyWith(
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6.0),
                            Text(
                              cita.doctorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.titleMd,
                            ),
                            const SizedBox(height: 2.0),
                            Text(
                              cita.location != null && cita.location!.trim().isNotEmpty
                                  ? '${cita.consultationType} · ${cita.location!.trim()}'
                                  : cita.consultationType,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.bodySm,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OutlinedButton(
                        onPressed: () => context.pushNamed(MyAppointmentWidget.routeName),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.primaryText,
                          side: BorderSide(color: theme.borderColor),
                          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                        ),
                        child: Text(
                          isEs ? 'Gestionar' : 'Manage',
                          style: theme.labelLg.copyWith(fontSize: 13.0),
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      ElevatedButton.icon(
                        onPressed: () => context.pushNamed(MyAppointmentWidget.routeName),
                        icon: Icon(Icons.visibility_outlined, size: 17.0, color: theme.onPrimary),
                        label: Text(
                          isEs ? 'Ver detalles' : 'View details',
                          style: theme.labelLg.copyWith(color: theme.onPrimary, fontSize: 13.0),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primary,
                          foregroundColor: theme.onPrimary,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;
    final isEs = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    final cityOnly = PatientLocationService.instance.currentCityOnly;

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
          child: SingleChildScrollView(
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
                    // 1. Hero Search Card
                    _buildHeroSearchCard(context, isDesktop, isEs),
                    SizedBox(height: isDesktop ? 40.0 : 28.0),

                    // 2. Medical Specialties (preserving original icons!)
                    _buildSpecialtiesSection(context, isDesktop, isEs),
                    SizedBox(height: isDesktop ? 40.0 : 28.0),

                    // 3. Doctors Near You
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEs ? 'Doctores cerca de ti' : 'Doctors near you',
                                style: theme.headlineMd,
                              ),
                              const SizedBox(height: 3.0),
                              Text(
                                isEs
                                    ? 'Especialistas disponibles en $cityOnly y localidades cercanas'
                                    : 'Specialists available in $cityOnly and nearby areas',
                                style: theme.bodySm,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12.0),
                        InkWell(
                          onTap: () => context.pushNamed(TopDoctorsWidget.routeName),
                          borderRadius: BorderRadius.circular(6.0),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
                            child: Text(
                              isEs ? 'Ver todos' : 'See all',
                              style: theme.labelLg.copyWith(color: theme.primary),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16.0),
                    FutureBuilder<List<DoctorItem>>(
                      future: DoctorsService.instance.getDoctors(
                        filterCity: PatientLocationService.instance.currentLocation,
                        maxSameCity: 8,
                        randomizeRotation: true,
                        limit: 8,
                      ),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return Container(
                            height: 240.0,
                            alignment: Alignment.center,
                            child: CircularProgressIndicator(color: theme.primary),
                          );
                        }

                        final doctors = snapshot.data ?? [];
                        if (doctors.isEmpty) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 32.0, horizontal: 20.0),
                            decoration: BoxDecoration(
                              color: theme.cardSurface,
                              borderRadius: BorderRadius.circular(12.0),
                              border: Border.all(color: theme.borderColor),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 48.0,
                                  height: 48.0,
                                  decoration: BoxDecoration(
                                    color: theme.primaryContainer,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(Icons.medical_services_outlined, size: 24.0, color: theme.onPrimaryContainer),
                                ),
                                const SizedBox(height: 12.0),
                                Text(
                                  isEs
                                      ? 'No se ha registrado ningún doctor en la aplicación'
                                      : 'No doctors have been registered in the application',
                                  textAlign: TextAlign.center,
                                  style: theme.bodyMd.copyWith(color: theme.secondaryText),
                                ),
                              ],
                            ),
                          );
                        }

                        if (screenWidth < 600) {
                          return Column(
                            children: doctors.take(6).map((d) => _buildMobileDoctorCard(context, d, isEs)).toList(),
                          );
                        }

                        final crossAxisCount = screenWidth >= 1024 ? 4 : 2;
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: doctors.length,
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
                            crossAxisSpacing: 20.0,
                            mainAxisSpacing: 20.0,
                            childAspectRatio: 0.57,
                          ),
                          itemBuilder: (context, index) => _buildDesktopDoctorGridCard(context, doctors[index], isEs),
                        );
                      },
                    ),
                    SizedBox(height: isDesktop ? 40.0 : 28.0),

                    // 4. Upcoming Appointment
                    _buildUpcomingScheduleSection(context, isDesktop, isEs),
                    const SizedBox(height: 24.0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/services/i18n_service.dart';
import '/services/medical_specialties_service.dart';
import '/index.dart';
import 'package:flutter/material.dart';
import 'doctor_specialities_model.dart';
export 'doctor_specialities_model.dart';

class DoctorSpecialitiesWidget extends StatefulWidget {
  const DoctorSpecialitiesWidget({super.key});

  static String routeName = 'DoctorSpecialities';
  static String routePath = '/doctorSpecialities';

  @override
  State<DoctorSpecialitiesWidget> createState() => _DoctorSpecialitiesWidgetState();
}

class _DoctorSpecialitiesWidgetState extends State<DoctorSpecialitiesWidget> {
  late DoctorSpecialitiesModel _model;
  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => DoctorSpecialitiesModel());
    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSpanish = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;
    final crossAxisCount = screenWidth > 1100
        ? 6
        : screenWidth > 768
            ? 4
            : 3;

    return Scaffold(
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
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          isSpanish ? 'Especialidades Médicas' : 'Medical Specialties',
                          style: theme.headlineMd,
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
            child: GridView.builder(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 24.0 : 16.0,
                vertical: 24.0,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 14.0,
                mainAxisSpacing: 14.0,
                childAspectRatio: 0.95,
              ),
              itemCount: MedicalSpecialtiesService.list.length,
              itemBuilder: (context, index) {
                final specialty = MedicalSpecialtiesService.list[index];
                return Material(
                  color: theme.cardSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                    side: BorderSide(color: theme.borderColor, width: 1.0),
                  ),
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
                    child: Padding(
                      padding: const EdgeInsets.all(10.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Conserva los iconos originales de Doctuario en contenedor circular Stitch
                          Container(
                            width: 56.0,
                            height: 56.0,
                            decoration: BoxDecoration(
                              color: theme.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: theme.primaryContainer, width: 2.0),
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
                          const SizedBox(height: 10.0),
                          Text(
                            specialty.getLocalizedName(isSpanish),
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
              },
            ),
          ),
        ),
      ),
    );
  }
}

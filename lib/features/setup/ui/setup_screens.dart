import 'package:flutter/material.dart';
import '../../../core/api/api_error.dart';
import 'package:country_picker/country_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/services/iap_service.dart';
import '../../../core/services/upload_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_input.dart';
import '../../../shared/widgets/plan_card.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../shared/models/subscription_plan_model.dart';
import '../../listings/data/listings_repository.dart';
import '../../subscription/data/subscription_repository.dart';
import '../bloc/setup_cubit.dart';
import 'payment_checkout_screen.dart';

/// Event types a vendor can declare it serves. Value sent is the API ENUM; the
/// UI shows the localized label. Empty selection = serves all event types.
const _kEventTypeValues = <String>[
  'WEDDING',
  'FUNERAL',
  'BIRTHDAY',
  'CORPORATE',
  'SOCIAL_PARTY',
];

String _eventTypeLabel(BuildContext context, String value) {
  final t = AppLocalizations.of(context);
  switch (value) {
    case 'WEDDING':
      return t.eventTypeWedding;
    case 'FUNERAL':
      return t.eventTypeFuneral;
    case 'BIRTHDAY':
      return t.eventTypeBirthday;
    case 'CORPORATE':
      return t.eventTypeCorporate;
    case 'SOCIAL_PARTY':
      return t.eventTypeSocialParty;
    default:
      return value;
  }
}

// ─── Shared Setup Widgets ────────────────────────────────────────────────────

class _SetupProgressBar extends StatelessWidget {
  final int step;
  final int total;

  const _SetupProgressBar({required this.step, required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 4,
      color: context.c.primaryLight,
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: step / total,
        child: Container(color: AppColors.primary),
      ),
    );
  }
}

class _SetupHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SetupHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.urbanist(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: context.c.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: GoogleFonts.urbanist(
            fontSize: 15,
            color: context.c.textSecondary,
          ),
        ),
      ],
    );
  }
}

PreferredSizeWidget _buildSetupAppBar(
  BuildContext context, {
  required int step,
  required int total,
}) {
  return AppBar(
    backgroundColor: context.c.surface,
    elevation: 0,
    leading: IconButton(
      icon: Icon(Icons.arrow_back_rounded,
          color: context.c.textPrimary),
      onPressed: () => context.pop(),
    ),
    title: Text(
      AppLocalizations.of(context).setupBusinessSetup,
      style: GoogleFonts.urbanist(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: context.c.textPrimary,
      ),
    ),
    centerTitle: true,
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(4),
      child: _SetupProgressBar(step: step, total: total),
    ),
  );
}

// ─── Step 1: Business Type ────────────────────────────────────────────────────

class SetupBusinessTypeScreen extends StatefulWidget {
  const SetupBusinessTypeScreen({super.key});

  @override
  State<SetupBusinessTypeScreen> createState() =>
      _SetupBusinessTypeScreenState();
}

class _SetupBusinessTypeScreenState extends State<SetupBusinessTypeScreen> {
  String? _selected;

  Widget _buildTypeCard({
    required String value,
    required String label,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _selected == value;
    return GestureDetector(
      onTap: () => setState(() => _selected = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? context.c.primaryLight : context.c.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : context.c.border,
            width: isSelected ? 2 : 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : context.c.divider,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : context.c.textSecondary,
                size: 26,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.urbanist(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? AppColors.primary
                          : context.c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: GoogleFonts.urbanist(
                      fontSize: 13,
                      color: context.c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle_rounded,
                  color: AppColors.primary, size: 22),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: context.c.surface,
      appBar: _buildSetupAppBar(context, step: 1, total: 6),
      body: SafeArea(
        child: Padding(
          padding: pagePadding(context, base: 24).add(const EdgeInsets.only(top: 28, bottom: 24)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SetupHeader(
                title: t.setupBusinessProfileTitle,
                subtitle: t.setupBusinessProfileSubtitle,
              ),
              const SizedBox(height: 32),
              _buildTypeCard(
                value: 'licensed',
                label: t.setupLicensedBusiness,
                subtitle: t.setupLicensedBusinessDesc,
                icon: Icons.verified_rounded,
              ),
              const SizedBox(height: 16),
              _buildTypeCard(
                value: 'freelancer',
                label: t.setupFreelancer,
                subtitle: t.setupFreelancerDesc,
                icon: Icons.person_rounded,
              ),
              const Spacer(),
              AppButton.primary(
                t.proceed,
                onTap: _selected != null
                    ? () {
                        context.read<SetupCubit>().setBusinessType(_selected!);
                        context.push(AppRoutes.setupProfile);
                      }
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Step 2: Business Profile ─────────────────────────────────────────────────

class SetupProfileScreen extends StatefulWidget {
  const SetupProfileScreen({super.key});

  @override
  State<SetupProfileScreen> createState() => _SetupProfileScreenState();
}

class _SetupProfileScreenState extends State<SetupProfileScreen> {
  final _descCtrl = TextEditingController();
  final Set<String> _selectedTags = {};
  final Set<String> _selectedEventTypes = {};
  final _uploads = UploadService();
  final _picker = ImagePicker();

  // Categories from the backend.
  List<CategoryOption> _categories = const [];
  bool _loadingCats = true;
  String? _catsError;

  // Business logo upload state.
  String? _logoUrl;
  bool _uploadingLogo = false;

  // Proof-of-ownership upload state.
  String? _proofUrl;
  String? _proofName;
  bool _uploadingProof = false;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _loadingCats = true;
      _catsError = null;
    });
    try {
      final cats = await ListingsRepository().categories();
      if (!mounted) return;
      setState(() {
        _categories = cats;
        _loadingCats = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _catsError = AppLocalizations.of(context).setupCouldNotLoadCategories;
        _loadingCats = false;
      });
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickLogo() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 85,
      );
      if (picked == null) return;
      setState(() => _uploadingLogo = true);
      final bytes = await picked.readAsBytes();
      final url = await _uploads.uploadVendorLogo(bytes, picked.name);
      if (!mounted) return;
      setState(() {
        _logoUrl = url;
        _uploadingLogo = false;
      });
    } catch (e) {
      if (mounted) setState(() => _uploadingLogo = false);
      _toast(humanizeError(e));
    }
  }

  Future<void> _pickProof() async {
    final t = AppLocalizations.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
        withData: true, // needed on web; also gives us bytes on mobile
      );
      if (result == null || result.files.isEmpty) return;
      final f = result.files.first;
      final bytes = f.bytes;
      if (bytes == null) {
        _toast(t.setupCouldNotReadFile);
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        _toast(t.setupFileTooLarge);
        return;
      }
      setState(() => _uploadingProof = true);
      final url = await _uploads.uploadDocument(bytes, f.name);
      if (!mounted) return;
      setState(() {
        _proofUrl = url;
        _proofName = f.name;
        _uploadingProof = false;
      });
    } catch (e) {
      if (mounted) setState(() => _uploadingProof = false);
      _toast(humanizeError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: context.c.surface,
      appBar: _buildSetupAppBar(context, step: 2, total: 6),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: pagePadding(context, base: 24).add(const EdgeInsets.only(top: 28, bottom: 24)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SetupHeader(
                      title: t.setupBusinessProfileTitle,
                      subtitle: t.setupBusinessProfileSubtitle,
                    ),
                    const SizedBox(height: 28),

                    // Logo upload
                    Center(
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: _uploadingLogo ? null : _pickLogo,
                            child: Container(
                              width: 100,
                              height: 100,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: context.c.primaryLight,
                                border: Border.all(
                                  color: AppColors.primary,
                                  width: 1.5,
                                  style: BorderStyle.solid,
                                ),
                                image: (_logoUrl != null && !_uploadingLogo)
                                    ? DecorationImage(
                                        image: NetworkImage(_logoUrl!),
                                        fit: BoxFit.cover,
                                      )
                                    : null,
                              ),
                              child: _uploadingLogo
                                  ? const Center(
                                      child: SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    )
                                  : (_logoUrl == null
                                      ? const Icon(
                                          Icons.camera_alt_outlined,
                                          color: AppColors.primary,
                                          size: 32,
                                        )
                                      : null),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            t.setupBusinessLogoOptional,
                            style: GoogleFonts.urbanist(
                              fontSize: 13,
                              color: context.c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Description
                    AppInput(
                      label: t.setupBusinessDescription,
                      hint: t.setupBusinessDescriptionHint,
                      controller: _descCtrl,
                      maxLines: 4,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                    ),
                    const SizedBox(height: 20),

                    // Proof of ownership
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              t.setupProofOfOwnership,
                              style: GoogleFonts.urbanist(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: context.c.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              t.setupProofOptionalFreelancers,
                              style: GoogleFonts.urbanist(
                                fontSize: 12,
                                color: context.c.textHint,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: _uploadingProof ? null : _pickProof,
                          child: Container(
                            width: double.infinity,
                            height: 120,
                            decoration: BoxDecoration(
                              color: _proofUrl != null
                                  ? context.c.primaryLight
                                  : context.c.divider,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _proofUrl != null
                                    ? AppColors.primary
                                    : context.c.border,
                                width: 1.5,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: _uploadingProof
                                  ? const [
                                      SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ]
                                  : _proofUrl != null
                                      ? [
                                          const Icon(
                                            Icons.check_circle_outline_rounded,
                                            color: AppColors.primary,
                                            size: 32,
                                          ),
                                          const SizedBox(height: 8),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 16),
                                            child: Text(
                                              _proofName ?? t.setupDocumentUploaded,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.urbanist(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            t.setupTapToReplace,
                                            style: GoogleFonts.urbanist(
                                              fontSize: 12,
                                              color: context.c.textSecondary,
                                            ),
                                          ),
                                        ]
                                      : [
                                          Icon(
                                            Icons.upload_file_outlined,
                                            color: context.c.textHint,
                                            size: 32,
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            t.setupTapToUpload,
                                            style: GoogleFonts.urbanist(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: context.c.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            t.setupUploadFileTypes,
                                            style: GoogleFonts.urbanist(
                                              fontSize: 12,
                                              color: context.c.textHint,
                                            ),
                                          ),
                                        ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Category tags
                    Text(
                      t.setupCategoryTags,
                      style: GoogleFonts.urbanist(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: context.c.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_loadingCats)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.primary),
                        ),
                      )
                    else if (_catsError != null)
                      Row(
                        children: [
                          Text(
                            _catsError!,
                            style: GoogleFonts.urbanist(
                                fontSize: 13, color: context.c.textSecondary),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _loadCategories,
                            child: Text(
                              t.retry,
                              style: GoogleFonts.urbanist(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      )
                    else if (_categories.isEmpty)
                      Text(
                        t.setupNoCategories,
                        style: GoogleFonts.urbanist(
                            fontSize: 13, color: context.c.textHint),
                      )
                    else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _categories.map((cat) {
                        final tag = cat.name;
                        final isSelected = _selectedTags.contains(tag);
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedTags.remove(tag);
                              } else {
                                _selectedTags.add(tag);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : context.c.surfaceElevated,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              tag,
                              style: GoogleFonts.urbanist(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: isSelected
                                    ? Colors.white
                                    : context.c.textSecondary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      t.eventTypesServedLabel,
                      style: GoogleFonts.urbanist(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: context.c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _kEventTypeValues.map((value) {
                        final isSelected = _selectedEventTypes.contains(value);
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedEventTypes.remove(value);
                              } else {
                                _selectedEventTypes.add(value);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : context.c.surfaceElevated,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _eventTypeLabel(context, value),
                              style: GoogleFonts.urbanist(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: isSelected
                                    ? Colors.white
                                    : context.c.textSecondary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            Padding(
              padding: pagePadding(context, base: 24).add(const EdgeInsets.only(top: 12, bottom: 32)),
              child: AppButton.primary(
                t.proceed,
                onTap: () {
                  final desc = _descCtrl.text.trim();
                  context.read<SetupCubit>().setProfile(
                        description: desc.isEmpty ? null : desc,
                        tags: _selectedTags,
                        eventTypes: _selectedEventTypes,
                        logoUrl: _logoUrl,
                        proofUrl: _proofUrl,
                      );
                  context.push(AppRoutes.setupLocation);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Step 3: Location ─────────────────────────────────────────────────────────

class SetupLocationScreen extends StatefulWidget {
  const SetupLocationScreen({super.key});

  @override
  State<SetupLocationScreen> createState() => _SetupLocationScreenState();
}

class _SetupLocationScreenState extends State<SetupLocationScreen> {
  String? _country;
  final _cityCtrl = TextEditingController();
  String _vendorType = 'both';
  bool _locating = false;

  @override
  void dispose() {
    _cityCtrl.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// GPS → reverse-geocode (OpenStreetMap Nominatim, keyless, works on web too)
  /// → fill the country + city fields.
  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) _toast(AppLocalizations.of(context).setupTurnOnLocation);
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) _toast(AppLocalizations.of(context).setupLocationDenied);
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.medium),
      );

      final res = await Dio().get(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'format': 'jsonv2',
          'lat': pos.latitude,
          'lon': pos.longitude,
          'zoom': 10,
          'addressdetails': 1,
        },
        options: Options(headers: {'User-Agent': 'PlanovarVendorApp/1.0'}),
      );
      final addr = (res.data is Map ? res.data['address'] : null) as Map?;
      final city = (addr?['city'] ??
              addr?['town'] ??
              addr?['village'] ??
              addr?['county'] ??
              addr?['state'])
          ?.toString();
      final country = addr?['country']?.toString();

      if (!mounted) return;
      setState(() {
        if (country != null && country.isNotEmpty) _country = country;
        if (city != null && city.isNotEmpty) _cityCtrl.text = city;
      });
      if (city == null || city.isEmpty) {
        if (mounted) _toast(AppLocalizations.of(context).setupCouldNotDetermineCity);
      }
    } catch (_) {
      if (mounted) _toast(AppLocalizations.of(context).setupCouldNotGetLocation);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showCountryPicker() {
    showCountryPicker(
      context: context,
      showPhoneCode: false,
      onSelect: (country) {
        setState(() => _country = country.name);
      },
      countryListTheme: CountryListThemeData(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        backgroundColor: context.c.surface,
        textStyle: GoogleFonts.urbanist(
            fontSize: 15, color: context.c.textPrimary),
        searchTextStyle: GoogleFonts.urbanist(
            fontSize: 15, color: context.c.textPrimary),
        bottomSheetHeight: MediaQuery.of(context).size.height * 0.7,
      ),
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String displayValue,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.urbanist(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.c.textSecondary),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: onTap,
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: context.c.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    displayValue,
                    style: GoogleFonts.urbanist(
                      fontSize: 15,
                      color: context.c.textPrimary,
                    ),
                  ),
                ),
                Icon(Icons.keyboard_arrow_down_rounded,
                    color: context.c.textHint),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRadioTile(String value, String label) {
    return GestureDetector(
      onTap: () => setState(() => _vendorType = value),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Radio<String>(
              value: value,
              groupValue: _vendorType,
              onChanged: (v) => setState(() => _vendorType = v!),
              activeColor: AppColors.primary,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.urbanist(
                fontSize: 15,
                color: context.c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: context.c.surface,
      appBar: _buildSetupAppBar(context, step: 3, total: 6),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: pagePadding(context, base: 24).add(const EdgeInsets.only(top: 28, bottom: 24)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SetupHeader(
                      title: t.setupLocationTitle,
                      subtitle: t.setupLocationSubtitle,
                    ),
                    const SizedBox(height: 28),

                    _buildDropdownField(
                      label: t.country,
                      displayValue: _country ?? t.selectCountry,
                      onTap: _showCountryPicker,
                    ),
                    const SizedBox(height: 16),
                    AppInput(
                      label: t.city,
                      hint: t.selectYourCity,
                      controller: _cityCtrl,
                      textInputAction: TextInputAction.done,
                    ),

                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                            child: Divider(color: context.c.border)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            t.orLabel,
                            style: GoogleFonts.urbanist(
                                fontSize: 13, color: context.c.textHint),
                          ),
                        ),
                        Expanded(
                            child: Divider(color: context.c.border)),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Use current location
                    GestureDetector(
                      onTap: _locating ? null : _useCurrentLocation,
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: context.c.primaryLight,
                          borderRadius: BorderRadius.circular(14),
                          border:
                              Border.all(color: AppColors.primary, width: 1.5),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_locating)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              )
                            else
                              const Icon(Icons.my_location_rounded,
                                  color: AppColors.primary, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              _locating
                                  ? t.setupLocating
                                  : t.setupUseCurrentLocation,
                              style: GoogleFonts.urbanist(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    Text(
                      t.setupVendorType,
                      style: GoogleFonts.urbanist(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: context.c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildRadioTile('products', t.setupProductsOnly),
                    _buildRadioTile('services', t.setupServicesOnly),
                    _buildRadioTile(
                        'both', t.setupBothProductsServices),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            Padding(
              padding: pagePadding(context, base: 24).add(const EdgeInsets.only(top: 12, bottom: 32)),
              child: AppButton.primary(
                t.proceed,
                onTap: () {
                  final city = _cityCtrl.text.trim();
                  context.read<SetupCubit>().setLocation(
                        country: _country ?? '',
                        city: city.isEmpty ? null : city,
                        vendorType: _vendorType,
                      );
                  context.push(AppRoutes.setupPlan);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Step 4: Plan ─────────────────────────────────────────────────────────────

class SetupPlanScreen extends StatefulWidget {
  const SetupPlanScreen({super.key});

  @override
  State<SetupPlanScreen> createState() => _SetupPlanScreenState();
}

class _SetupPlanScreenState extends State<SetupPlanScreen> {
  final _subscriptions = SubscriptionRepository();
  late Future<List<SubscriptionPlanModel>> _plansFuture;
  bool _yearly = false;

  @override
  void initState() {
    super.initState();
    _plansFuture = _subscriptions.listPlans();
  }

  void _setYearly(bool yearly) {
    setState(() => _yearly = yearly);
    context.read<SetupCubit>().setBillingCycle(yearly ? 'YEARLY' : 'MONTHLY');
  }

  // Plan selection is carried in SetupCubit; subscribe runs at submit (KYC step).
  void _selectPlan(SubscriptionPlanModel plan) {
    context.read<SetupCubit>().setPlan(plan.id, tier: plan.tier);
    context.push(AppRoutes.setupKyc);
  }

  void _skip() {
    context.read<SetupCubit>().setPlan(null); // stays on Basic
    context.push(AppRoutes.setupKyc);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: context.c.surface,
      appBar: _buildSetupAppBar(context, step: 4, total: 6),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: pagePadding(context, base: 24).add(const EdgeInsets.only(top: 28, bottom: 24)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SetupHeader(
                title: t.setupChoosePlanTitle,
                subtitle: t.setupChoosePlanSubtitle,
              ),
              const SizedBox(height: 24),
              BillingToggle(yearly: _yearly, onChanged: _setYearly),
              const SizedBox(height: 24),
              FutureBuilder<List<SubscriptionPlanModel>>(
                future: _plansFuture,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snap.hasError || !snap.hasData) {
                    return Column(
                      children: [
                        Text(
                          t.setupCouldNotLoadPlans,
                          style: GoogleFonts.urbanist(
                            fontSize: 14, color: context.c.textSecondary),
                        ),
                        const SizedBox(height: 12),
                        AppButton.secondary(t.retry,
                            onTap: () => setState(
                                () => _plansFuture = _subscriptions.listPlans())),
                      ],
                    );
                  }
                  final plans = snap.data!;
                  return Column(
                    children: [
                      for (final plan in plans) ...[
                        PlanCard(
                          icon: plan.tier == 'GOLD'
                              ? '👑'
                              : plan.tier == 'PREMIUM'
                                  ? '⭐'
                                  : '🌱',
                          name: plan.name,
                          amount: plan.amountLabel(yearly: _yearly),
                          period: plan.periodLabel(yearly: _yearly),
                          features: plan.features,
                          style: plan.tier == 'PREMIUM'
                              ? PlanStyle.popular
                              : plan.tier == 'GOLD'
                                  ? PlanStyle.gold
                                  : PlanStyle.basic,
                          ctaLabel: t.setupSelectPlan(plan.name),
                          onSelect: () => _selectPlan(plan),
                        ),
                        const SizedBox(height: 18),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed: _skip,
                  child: Text(
                    t.setupSkipForNow,
                    style: GoogleFonts.urbanist(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: context.c.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Step 5: KYC / Verify identity ─────────────────────────────────────────────

class SetupKycScreen extends StatefulWidget {
  const SetupKycScreen({super.key});

  @override
  State<SetupKycScreen> createState() => _SetupKycScreenState();
}

class _SetupKycScreenState extends State<SetupKycScreen> {
  final _uploads = UploadService();
  final _iap = IapService();
  bool _iapSupported = false;
  bool _iapInFlight = false; // a store purchase is being processed

  String? _ninUrl, _ninName;
  bool _uploadingNin = false;
  String? _cacUrl, _cacName;
  bool _uploadingCac = false;
  String _idType = 'national_id'; // passport | national_id | drivers_license

  @override
  void initState() {
    super.initState();
    // Mobile only: prepare the store purchase listener. On success the backend
    // has already activated the plan, so we simply finish the setup wizard —
    // the same terminal step the web checkout reaches.
    _iap.start(
      onSuccess: (_) => _finishSetupAfterPurchase(),
      onError: (message) {
        if (mounted && _iapInFlight) _toast(message);
        _finishSetupAfterPurchase();
      },
      onCanceled: () {
        if (mounted && _iapInFlight) {
          _toast(AppLocalizations.of(context).setupPaymentNotCompleted);
        }
        _finishSetupAfterPurchase();
      },
    );
    _iap.isSupported().then((v) {
      if (mounted) setState(() => _iapSupported = v);
    });
  }

  @override
  void dispose() {
    _iap.dispose();
    super.dispose();
  }

  void _finishSetupAfterPurchase() {
    if (!mounted || !_iapInFlight) return;
    _iapInFlight = false;
    context.go(AppRoutes.setupSuccess);
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickDoc({required bool isNin}) async {
    final t = AppLocalizations.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final f = result.files.first;
      final bytes = f.bytes;
      if (bytes == null) {
        _toast(t.setupCouldNotReadFile);
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        _toast(t.setupFileTooLarge);
        return;
      }
      setState(() => isNin ? _uploadingNin = true : _uploadingCac = true);
      final url = await _uploads.uploadDocument(bytes, f.name);
      if (!mounted) return;
      setState(() {
        if (isNin) {
          _ninUrl = url;
          _ninName = f.name;
          _uploadingNin = false;
        } else {
          _cacUrl = url;
          _cacName = f.name;
          _uploadingCac = false;
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _uploadingNin = false;
          _uploadingCac = false;
        });
      }
      _toast(humanizeError(e));
    }
  }

  Widget _uploadBox({
    required String label,
    required String? url,
    required String? name,
    required bool uploading,
    required VoidCallback onTap,
  }) {
    final t = AppLocalizations.of(context);
    final done = url != null;
    return GestureDetector(
      onTap: uploading ? null : onTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        height: 110,
        decoration: BoxDecoration(
          color: done ? context.c.primaryLight : context.c.divider,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: done ? AppColors.primary : context.c.border,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: uploading
              ? const [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.primary),
                  ),
                ]
              : done
                  ? [
                      const Icon(Icons.check_circle_outline_rounded,
                          color: AppColors.primary, size: 30),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          name ?? t.setupUploaded,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.urbanist(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary),
                        ),
                      ),
                      Text(t.setupTapToReplace,
                          style: GoogleFonts.urbanist(
                              fontSize: 12, color: context.c.textSecondary)),
                    ]
                  : [
                      Icon(Icons.upload_file_outlined,
                          color: context.c.textHint, size: 30),
                      const SizedBox(height: 8),
                      Text(label,
                          style: GoogleFonts.urbanist(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.c.textSecondary)),
                      Text(t.setupUploadFileTypes,
                          style: GoogleFonts.urbanist(
                              fontSize: 12, color: context.c.textHint)),
                    ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.c.surface,
      appBar: _buildSetupAppBar(context, step: 5, total: 6),
      body: SafeArea(
        child: BlocConsumer<SetupCubit, SetupState>(
          listener: (context, state) async {
            if (state.status == SetupStatus.success) {
              // Paid plans require payment collection before finishing. (Basic
              // returns no checkout URL and falls straight through to success.)
              final url = state.checkoutUrl;
              final payRef = state.paymentReference;
              final isPaid = url != null && url.isNotEmpty && payRef != null;

              // Mobile: charge through the native store instead of the Paystack
              // web checkout. On any terminal outcome the IAP callbacks finish
              // the wizard (see initState), so return without navigating here.
              final cubit = context.read<SetupCubit>();
              final tier = cubit.planTier;
              if (isPaid &&
                  _iapSupported &&
                  tier != null &&
                  IapService.productIdFor(tier, cubit.billingCycle) != null) {
                _iapInFlight = true;
                try {
                  await _iap.buy(tier, cubit.billingCycle);
                } catch (e) {
                  if (mounted) _toast(humanizeError(e));
                  _finishSetupAfterPurchase();
                }
                return;
              }

              // Web/desktop: collect payment via the hosted Paystack checkout.
              if (isPaid) {
                final reference = await Navigator.of(context).push<String>(
                  MaterialPageRoute(
                    builder: (_) => PaymentCheckoutScreen(
                      checkoutUrl: url,
                      reference: payRef,
                    ),
                  ),
                );
                if (!context.mounted) return;
                if (reference != null) {
                  try {
                    await context.read<SetupCubit>().verifyPayment(reference);
                  } catch (_) {/* surfaced below if not active */}
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          AppLocalizations.of(context).setupPaymentNotCompleted),
                    ),
                  );
                }
              }
              if (context.mounted) context.go(AppRoutes.setupSuccess);
            } else if (state.status == SetupStatus.error) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    content: Text(state.error ??
                        AppLocalizations.of(context).setupSomethingWentWrong)),
              );
            }
          },
          builder: (context, state) {
            final t = AppLocalizations.of(context);
            final submitting = state.status == SetupStatus.submitting;
            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: pagePadding(context, base: 24).add(const EdgeInsets.only(top: 28, bottom: 24)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SetupHeader(
                          title: t.setupVerifyIdentityTitle,
                          subtitle: t.setupVerifyIdentitySubtitle,
                        ),
                        const SizedBox(height: 28),
                        Text(
                          t.setupIdTypeLabel,
                          style: GoogleFonts.urbanist(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: context.c.textSecondary),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ('passport', t.idTypePassport),
                            ('national_id', t.idTypeNationalId),
                            ('drivers_license', t.idTypeDriversLicense),
                          ]
                              .map((e) => ChoiceChip(
                                    label: Text(e.$2),
                                    selected: _idType == e.$1,
                                    onSelected: (_) =>
                                        setState(() => _idType = e.$1),
                                  ))
                              .toList(),
                        ),
                        const SizedBox(height: 16),
                        _uploadBox(
                          label: t.setupUploadNin,
                          url: _ninUrl,
                          name: _ninName,
                          uploading: _uploadingNin,
                          onTap: () => _pickDoc(isNin: true),
                        ),
                        _uploadBox(
                          label: t.setupUploadCac,
                          url: _cacUrl,
                          name: _cacName,
                          uploading: _uploadingCac,
                          onTap: () => _pickDoc(isNin: false),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: pagePadding(context, base: 24).add(const EdgeInsets.only(top: 12, bottom: 32)),
                  child: Column(
                    children: [
                      AppButton.primary(
                        submitting ? t.setupSettingUp : t.setupFinishSetup,
                        onTap: submitting
                            ? null
                            : () {
                                final cubit = context.read<SetupCubit>();
                                cubit.setIdType(_idType);
                                // Keep the proof captured on the profile step if
                                // no business-registration doc was uploaded here.
                                cubit.setKyc(
                                  ninUrl: _ninUrl,
                                  cacUrl: _cacUrl ?? cubit.cacUrl,
                                );
                                // Business name was captured at registration.
                                cubit.submit(businessName: cubit.businessName);
                              },
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t.setupCompleteVerificationLater,
                        style: GoogleFonts.urbanist(
                            fontSize: 12, color: context.c.textHint),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ─── Step 6: Success ──────────────────────────────────────────────────────────

class SetupSuccessScreen extends StatelessWidget {
  const SetupSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: context.c.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: pagePadding(context, base: 24).add(const EdgeInsets.only(top: 48, bottom: 40)),
          child: Column(
            children: [
              // Success icon
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: Color(0xFF22C55E),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 44,
                ),
              ),
              const SizedBox(height: 28),

              Text(
                t.setupAllSet,
                style: GoogleFonts.urbanist(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: context.c.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                t.setupProfileLive,
                style: GoogleFonts.urbanist(
                  fontSize: 15,
                  color: context.c.textSecondary,
                  height: 1.6,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),

              // Action cards
              _ActionCard(
                icon: Icons.add_business_rounded,
                title: t.setupAddFirstListing,
                subtitle: t.setupAddFirstListingSub,
                onTap: () => context.go(AppRoutes.listings),
              ),
              const SizedBox(height: 12),
              _ActionCard(
                icon: Icons.workspace_premium_rounded,
                title: t.setupUpgradePlan,
                subtitle: t.setupUpgradePlanSub,
                onTap: () => context.go(AppRoutes.listings),
              ),
              const SizedBox(height: 40),

              AppButton.primary(
                t.setupGoToDashboard,
                onTap: () => context.go(AppRoutes.home),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: context.c.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.c.border, width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: context.c.primaryLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.urbanist(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.urbanist(
                      fontSize: 13,
                      color: context.c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded,
                color: context.c.textHint, size: 16),
          ],
        ),
      ),
    );
  }
}

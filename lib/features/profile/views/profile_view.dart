import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/providers/theme_provider.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/api_client_notifier.dart';
import '../../../core/widgets/main_layout.dart';
import '../../../core/widgets/cl_backdrop.dart';
import '../../../core/widgets/cl_components.dart';
import '../../../core/utils/cl_formatters.dart';
import '../../auth/views/login_view.dart';
import '../providers/profile_provider.dart';
import '../models/profile_model.dart';
import '../models/sub_member_model.dart';
import '../../../core/providers/sat_catalogs_provider.dart';
import '../../../core/models/sat_catalogs_model.dart';
import 'health_view.dart';
import '../../../core/widgets/custom_premium_app_bar.dart';
import 'package:app_arzsuite/core/widgets/toast_alerts.dart';
import '../../../core/services/resend_service.dart';
import 'package:intl/intl.dart';
import '../../../core/network/api_endpoints.dart';

final userPaymentsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final apiClient = ref.watch(apiClientNotifierProvider);
  if (apiClient.token == null || apiClient.token!.isEmpty) {
    return <String, dynamic>{};
  }
  final response = await apiClient.dio.get('/deportivo/payments/my-payments');
  if (response.statusCode == 200 && response.data['success'] == true) {
    return response.data['data'] as Map<String, dynamic>;
  }
  throw Exception('No se pudieron obtener las finanzas');
});

class ProfileView extends ConsumerStatefulWidget {
  const ProfileView({super.key});

  @override
  ConsumerState<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends ConsumerState<ProfileView> {
  final ImagePicker _picker = ImagePicker();

  bool _isSearchingCp = false;
  String? _lastSearchedCp;
  
  // Finance Tabs
  int _financeTabIndex = 0; // 0 = Pendientes, 1 = Historial (Pagados)
  String _financeSearchQuery = '';
  bool _financeSortDateAscending = false;
  String _selectedFinanceMonth = 'auto';
  final TextEditingController _financeSearchController = TextEditingController();

  // Controllers Flag
  bool _isInit = false;

  // Address Controllers
  final TextEditingController _streetCtrl = TextEditingController();
  final TextEditingController _extNumCtrl = TextEditingController();
  final TextEditingController _intNumCtrl = TextEditingController();
  final TextEditingController _coloniaCtrl = TextEditingController();
  final TextEditingController _ciudadCtrl = TextEditingController();
  final TextEditingController _estadoCtrl = TextEditingController();
  final TextEditingController _cpCtrl = TextEditingController();

  // Fiscal Controllers
  final TextEditingController _rfcCtrl = TextEditingController();
  final TextEditingController _razonSocialCtrl = TextEditingController();
  final TextEditingController _regimenCtrl = TextEditingController();
  final TextEditingController _usoCfdiCtrl = TextEditingController();

  // Fiscal Address Controllers
  bool _isSameAddress = true;
  final TextEditingController _fiscalStreetCtrl = TextEditingController();
  final TextEditingController _fiscalExtNumCtrl = TextEditingController();
  final TextEditingController _fiscalIntNumCtrl = TextEditingController();
  final TextEditingController _fiscalColoniaCtrl = TextEditingController();
  final TextEditingController _fiscalCiudadCtrl = TextEditingController();
  final TextEditingController _fiscalEstadoCtrl = TextEditingController();
  final TextEditingController _fiscalCpCtrl = TextEditingController();
  String? _lastSearchedFiscalCp;

  @override
  void initState() {
    super.initState();
    _cpCtrl.addListener(() => _onCpChanged(false));
    _fiscalCpCtrl.addListener(() => _onCpChanged(true));
  }

  ImageProvider? _getProfileImage(String? pictureData) {
    if (pictureData == null || pictureData.isEmpty) return null;

    if (pictureData.startsWith('http')) {
      final uri = Uri.parse(pictureData);
      final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      final newUri = uri
          .replace(queryParameters: {...uri.queryParameters, 't': timestamp});
      return NetworkImage(newUri.toString());
    } else if (pictureData.startsWith('/') && pictureData.length < 1000) {
      final domain = ApiEndpoints.baseUrlCakePHP.replaceAll('/api/', '');
      final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      return NetworkImage('$domain$pictureData?t=$timestamp');
    }

    try {
      String base64String =
          pictureData.contains(',') ? pictureData.split(',').last : pictureData;
      base64String = base64String.replaceAll(RegExp(r'\s+'), '');
      if (base64String.length % 4 > 0) {
        base64String += '=' * (4 - base64String.length % 4);
      }
      return MemoryImage(base64Decode(base64String));
    } catch (e) {
      debugPrint('Error decoding base64 profile picture: $e');
      return null;
    }
  }

  void _onCpChanged(bool isFiscal) {
    final ctrl = isFiscal ? _fiscalCpCtrl : _cpCtrl;
    final lastSearched = isFiscal ? _lastSearchedFiscalCp : _lastSearchedCp;
    final cp = ctrl.text.trim();
    if (cp.length == 5 && int.tryParse(cp) != null && cp != lastSearched) {
      _fetchAddressByCp(cp, isFiscal);
    }
  }

  Future<void> _fetchAddressByCp(String cp, bool isFiscal) async {
    if (!mounted) return;
    setState(() => _isSearchingCp = true);
    if (isFiscal) {
      _lastSearchedFiscalCp = cp;
    } else {
      _lastSearchedCp = cp;
    }

    try {
      final dio = Dio();
      const apiKey = 'AIzaSyBAHAj21BJ9bkYfA8GlUsJdglNtCTl63kA';
      final response = await dio.get(
        'https://maps.googleapis.com/maps/api/geocode/json',
        queryParameters: {
          'components': 'postal_code:$cp|country:MX',
          'key': apiKey,
          'language': 'es',
        },
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data as Map<String, dynamic>;

        if (data['status'] == 'OK' && (data['results'] as List).isNotEmpty) {
          final result = data['results'][0] as Map<String, dynamic>;
          final components =
              result['address_components'] as List<dynamic>? ?? [];

          String estado = '';
          String ciudad = '';
          String coloniaSola = '';

          for (var comp in components) {
            final types = comp['types'] as List<dynamic>? ?? [];
            if (types.contains('administrative_area_level_1')) {
              estado = comp['long_name'];
            }
            // Locality means City, administrative_area_level_2 means Municipality
            if (types.contains('locality') ||
                types.contains('administrative_area_level_2')) {
              ciudad = comp['long_name'];
            }
            if (types.contains('sublocality') ||
                types.contains('neighborhood') ||
                types.contains('sublocality_level_1')) {
              coloniaSola = comp['long_name'];
            }
          }

          if (!mounted) return;
          setState(() {
            if (isFiscal) {
              if (estado.isNotEmpty) _fiscalEstadoCtrl.text = estado;
              _fiscalCiudadCtrl.text = ciudad.isNotEmpty ? ciudad : estado;
            } else {
              if (estado.isNotEmpty) _estadoCtrl.text = estado;
              _ciudadCtrl.text = ciudad.isNotEmpty ? ciudad : estado;
            }
          });

          // Google sometimes provides an array of localities inside the postal code area
          final localities = result['postcode_localities'] as List<dynamic>?;

          if (localities != null && localities.isNotEmpty) {
            final colonias = localities.map((e) => e.toString()).toList();
            if (colonias.length == 1) {
              setState(() {
                if (isFiscal) {
                  _fiscalColoniaCtrl.text = colonias[0];
                } else {
                  _coloniaCtrl.text = colonias[0];
                }
              });
            } else {
              _showColoniaSelector(colonias, isFiscal);
            }
          } else if (coloniaSola.isNotEmpty) {
            setState(() {
              if (isFiscal) {
                _fiscalColoniaCtrl.text = coloniaSola;
              } else {
                _coloniaCtrl.text = coloniaSola;
              }
            });
          }
        } else {
          throw Exception('No result geometry found');
        }
      }
    } catch (e) {
      debugPrint('Error fetching CP with Google Maps: $e');
      if (!mounted) return;
      ToastAlerts.showWarning(
          context, 'No se encontró información extra para este código postal.');
    } finally {
      if (mounted) {
        setState(() => _isSearchingCp = false);
      }
    }
  }

  void _showColoniaSelector(List<String> colonias, bool isFiscal) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Selecciona tu Colonia',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: colonias.length,
                  itemBuilder: (context, index) {
                    final colonia = colonias[index];
                    return ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 24),
                      title: Text(colonia),
                      leading: const Icon(Icons.location_city_rounded,
                          color: AppTheme.primaryColor),
                      onTap: () {
                        setState(() {
                          if (isFiscal) {
                            _fiscalColoniaCtrl.text = colonia;
                          } else {
                            _coloniaCtrl.text = colonia;
                          }
                        });
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showGenericSelector(String title, List<String> options,
      TextEditingController controller, IconData icon) {
    String searchQuery = '';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return StatefulBuilder(
                builder: (BuildContext context, StateSetter setModalState) {
              final filteredOptions = options
                  .where((o) =>
                      o.toLowerCase().contains(searchQuery.toLowerCase()))
                  .toList();

              return Container(
                padding: const EdgeInsets.only(top: 24, bottom: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: TextField(
                        autofocus: false,
                        decoration: InputDecoration(
                          hintText: 'Escribe para buscar...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 0),
                        ),
                        onChanged: (value) {
                          setModalState(() {
                            searchQuery = value;
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView.builder(
                        controller: scrollController,
                        itemCount: filteredOptions.length,
                        itemBuilder: (context, index) {
                          final option = filteredOptions[index];
                          final isSelected = controller.text == option;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 4),
                            title: Text(option,
                                style: TextStyle(
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color:
                                      isSelected ? AppTheme.primaryColor : null,
                                )),
                            leading: Icon(icon,
                                color: isSelected
                                    ? AppTheme.primaryColor
                                    : AppTheme.neutral400),
                            trailing: isSelected
                                ? const Icon(Icons.check_circle_rounded,
                                    color: AppTheme.primaryColor)
                                : null,
                            onTap: () {
                              setState(() {
                                controller.text = option;
                              });
                              Navigator.pop(context);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            });
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _streetCtrl.dispose();
    _extNumCtrl.dispose();
    _intNumCtrl.dispose();
    _coloniaCtrl.dispose();
    _ciudadCtrl.dispose();
    _estadoCtrl.dispose();
    _cpCtrl.dispose();
    _rfcCtrl.dispose();
    _razonSocialCtrl.dispose();
    _regimenCtrl.dispose();
    _usoCfdiCtrl.dispose();

    _fiscalStreetCtrl.dispose();
    _fiscalExtNumCtrl.dispose();
    _fiscalIntNumCtrl.dispose();
    _fiscalColoniaCtrl.dispose();
    _fiscalCiudadCtrl.dispose();
    _fiscalEstadoCtrl.dispose();
    _fiscalCpCtrl.dispose();
    _financeSearchController.dispose();
    super.dispose();
  }

  void _onLogout() {
    ref.read(authProvider.notifier).logout();
    ref.read(apiClientNotifierProvider.notifier).updateToken('');
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginView()),
      (route) => false,
    );
  }

  Future<void> _onEditPhoto() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
        maxWidth: 1024,
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);

      String mimeType = image.mimeType ?? 'image/jpeg';
      if (!mimeType.startsWith('image/')) {
        mimeType = 'image/jpeg';
      }
      final dataUri = 'data:$mimeType;base64,$base64Image';

      if (!mounted) return;

      // Mostrar feedback de carga
      ToastAlerts.showWarning(context, 'Subiendo foto de perfil...');

      await ref.read(profileProvider.notifier).updateProfile(
            profilePictureBase64: dataUri,
          );

      if (!mounted) return;
      ToastAlerts.showSuccess(context, 'Foto de perfil actualizada');
    } catch (e) {
      if (!mounted) return;
      ToastAlerts.showError(context, 'Error al subir la foto: $e');
    }
  }

  void _initControllers(ProfileModel profile) {
    if (_isInit) return;

    final personalAddress = profile.personalAddress ?? {};
    _streetCtrl.text = personalAddress['street'] ?? '';
    _extNumCtrl.text = personalAddress['ext_number'] ?? '';
    _intNumCtrl.text = personalAddress['int_number'] ?? '';
    _coloniaCtrl.text = personalAddress['neighborhood'] ?? '';
    _ciudadCtrl.text = personalAddress['city'] ?? '';
    _estadoCtrl.text = personalAddress['state'] ?? '';
    final initialCp = personalAddress['zip_code'] ?? '';
    _lastSearchedCp = initialCp;
    _cpCtrl.text = initialCp;

    final fiscalData = profile.fiscalData ?? {};
    _rfcCtrl.text = fiscalData['rfc'] ?? profile.rfc ?? '';
    _razonSocialCtrl.text = fiscalData['business_name'] ?? '';
    _regimenCtrl.text = fiscalData['tax_regime'] ?? '';
    _usoCfdiCtrl.text = fiscalData['cfdi_use'] ?? '';

    _isSameAddress = fiscalData['is_same_address'] ?? true;
    _fiscalStreetCtrl.text = fiscalData['street'] ?? '';
    _fiscalExtNumCtrl.text = fiscalData['ext_number'] ?? '';
    _fiscalIntNumCtrl.text = fiscalData['int_number'] ?? '';
    _fiscalColoniaCtrl.text = fiscalData['neighborhood'] ?? '';
    _fiscalCiudadCtrl.text = fiscalData['city'] ?? '';
    _fiscalEstadoCtrl.text = fiscalData['state'] ?? '';
    final initialFiscalCp = fiscalData['zip_code'] ?? '';
    _lastSearchedFiscalCp = initialFiscalCp;
    _fiscalCpCtrl.text = initialFiscalCp;

    _isInit = true;
  }

  Future<void> _saveAddress(ProfileModel profile) async {
    final updatedAddress =
        Map<String, dynamic>.from(profile.personalAddress ?? {});
    updatedAddress['street'] = _streetCtrl.text.trim();
    updatedAddress['ext_number'] = _extNumCtrl.text.trim();
    updatedAddress['int_number'] = _intNumCtrl.text.trim();
    updatedAddress['neighborhood'] = _coloniaCtrl.text.trim();
    updatedAddress['city'] = _ciudadCtrl.text.trim();
    updatedAddress['state'] = _estadoCtrl.text.trim();
    updatedAddress['zip_code'] = _cpCtrl.text.trim();

    try {
      await ref
          .read(profileProvider.notifier)
          .updateProfile(personalAddress: updatedAddress);
      if (!mounted) return;
      ToastAlerts.showSuccess(context, 'Dirección actualizada');
    } catch (e) {
      if (!mounted) return;
      ToastAlerts.showError(context, 'Error: $e');
    }
  }

  Future<void> _saveFiscalData(ProfileModel profile) async {
    final updatedFiscal = Map<String, dynamic>.from(profile.fiscalData ?? {});
    updatedFiscal['rfc'] = _rfcCtrl.text.trim();
    updatedFiscal['business_name'] = _razonSocialCtrl.text.trim();
    updatedFiscal['tax_regime'] = _regimenCtrl.text.trim();
    updatedFiscal['cfdi_use'] = _usoCfdiCtrl.text.trim();

    updatedFiscal['is_same_address'] = _isSameAddress;
    if (!_isSameAddress) {
      updatedFiscal['street'] = _fiscalStreetCtrl.text.trim();
      updatedFiscal['ext_number'] = _fiscalExtNumCtrl.text.trim();
      updatedFiscal['int_number'] = _fiscalIntNumCtrl.text.trim();
      updatedFiscal['neighborhood'] = _fiscalColoniaCtrl.text.trim();
      updatedFiscal['city'] = _fiscalCiudadCtrl.text.trim();
      updatedFiscal['state'] = _fiscalEstadoCtrl.text.trim();
      updatedFiscal['zip_code'] = _fiscalCpCtrl.text.trim();
    } else {
      updatedFiscal['street'] = _streetCtrl.text.trim();
      updatedFiscal['ext_number'] = _extNumCtrl.text.trim();
      updatedFiscal['int_number'] = _intNumCtrl.text.trim();
      updatedFiscal['neighborhood'] = _coloniaCtrl.text.trim();
      updatedFiscal['city'] = _ciudadCtrl.text.trim();
      updatedFiscal['state'] = _estadoCtrl.text.trim();
      updatedFiscal['zip_code'] = _cpCtrl.text.trim();
    }

    try {
      await ref
          .read(profileProvider.notifier)
          .updateProfile(fiscalData: updatedFiscal);
      if (!mounted) return;
      ToastAlerts.showSuccess(context, 'Datos fiscales actualizados');
    } catch (e) {
      if (!mounted) return;
      ToastAlerts.showError(context, 'Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final currentMember = ref.watch(authProvider);
    ref.watch(satCatalogsProvider); // Trigger catalog fetch early
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return MainLayout(
      activeIndex: 3,
      child: profileAsync.when(
        data: (profile) {
          if (profile == null) {
            return const Center(child: Text('Perfil no encontrado'));
          }

          if (!_isInit) _initControllers(profile);

          return RefreshIndicator(
            backgroundColor: cs.surfaceContainerLow,
            color: cs.primary,
            onRefresh: () async {
              _isInit = false;
              await ref
                  .read(profileProvider.notifier)
                  .fetchProfile(isBackgroundRefresh: true);
            },
            child: ListView(
              padding: const EdgeInsets.only(bottom: ClTokens.bottomBarClearance + 24),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _buildProfileHero(context, profile),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ClTokens.marginCompact),
                  child: Column(
                    key: const ValueKey('profile_premium_grid'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ClCard(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                        child: Column(
                          children: [
                            ClListItem(
                              icon: Icons.badge_outlined,
                              title: 'Membresía',
                              subtitle: 'Datos y familia',
                              onTap: () => _navigateToSection(
                                context,
                                'Membresía',
                                'Información de tu cuenta',
                                Icons.person_outline_rounded,
                                (ctx, r, p) => _buildAccountTab(ctx, r, p),
                              ),
                            ),
                            if (currentMember?.hasPermission('financial.view') ?? true) ...[
                              const Divider(height: 1),
                              ClListItem(
                                icon: Icons.receipt_long_outlined,
                                title: 'Saldos y pagos',
                                subtitle: 'Al corriente',
                                onTap: () => _navigateToSection(
                                  context,
                                  'Saldos y pagos',
                                  'Consulta de saldos y cargos',
                                  Icons.account_balance_wallet_outlined,
                                  (ctx, r, p) => _buildFinancesTab(ctx, r, p),
                                ),
                              ),
                            ],
                            const Divider(height: 1),
                            ClListItem(
                              icon: Icons.tune_rounded,
                              title: 'Preferencias',
                              subtitle: 'Avisos y apariencia',
                              onTap: () => _navigateToSection(
                                context,
                                'Preferencias',
                                'Preferencias de la aplicación',
                                Icons.settings_outlined,
                                (ctx, r, p) => _buildSettingsTab(ctx, r, p),
                              ),
                            ),
                            const Divider(height: 1),
                            ClListItem(
                              icon: Icons.shield_outlined,
                              title: 'Privacidad',
                              subtitle: 'Aviso y permisos',
                              onTap: () async {
                                final url = Uri.parse(
                                    'https://www.centrolibanes.org.mx/index.php/avisos-de-privacidad');
                                if (await canLaunchUrl(url)) {
                                  await launchUrl(url, mode: LaunchMode.externalApplication);
                                }
                              },
                            ),
                            if (currentMember?.hasPermission('health.medical_data') ?? false) ...[
                              const Divider(height: 1),
                              ClListItem(
                                icon: Icons.favorite_outline_rounded,
                                title: 'Salud y expediente',
                                subtitle: 'Signos vitales y consultas',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const MainLayout(
                                      activeIndex: 2,
                                      child: HealthView(),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const Divider(height: 1),
                            ClListItem(
                              icon: Icons.logout_rounded,
                              title: 'Cerrar sesión',
                              isDestructive: true,
                              showChevron: false,
                              onTap: () => _showLogoutConfirmation(context, ref),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Center(
                        child: Text(
                          'Centro Libanés · Socio ${profile.entityid}',
                          style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => Center(
            child: CircularProgressIndicator(color: cs.primary)),
        error: (error, _) => Center(child: Text('Error: $error')),
      ),
    );
  }

  Future<void> _showLogoutConfirmation(BuildContext context, WidgetRef ref) async {
    final confirmed = await showClConfirmBottomSheet(
      context: context,
      title: '¿Cerrar sesión?',
      description: 'Tendrás que volver a ingresar tu número de socio y el código de WhatsApp.',
      safeButtonLabel: 'Quedarme',
      destructiveButtonLabel: 'Cerrar sesión',
    );
    if (confirmed == true && context.mounted) {
      _performFullLogout(ref);
    }
  }

  void _performFullLogout(WidgetRef ref) {
    ref.read(authProvider.notifier).logout();
    ref.read(apiClientNotifierProvider.notifier).updateToken('');
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginView()),
      (route) => false,
    );
  }

  void _navigateToSection(
      BuildContext context,
      String title,
      String subtitle,
      IconData icon,
      Widget Function(BuildContext, WidgetRef, ProfileModel) builder) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Consumer(
          builder: (context, ref, _) {
            final profileAsync = ref.watch(profileProvider);
            return profileAsync.when(
              data: (profile) {
                if (profile == null)
                  return const Scaffold(
                      body: Center(child: Text('Perfil no encontrado')));
                return MainLayout(
                  activeIndex: 3,
                  child: Scaffold(
                    backgroundColor: Colors.transparent,
                    body: ClBackdrop(
                      child: Column(
                        children: [
                          ClDetailTopBar(title: title),
                          Expanded(
                            child: builder(context, ref, profile),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
              loading: () => const Scaffold(
                  body: Center(
                      child: CircularProgressIndicator(
                          color: AppTheme.primaryColor))),
              error: (err, _) =>
                  Scaffold(body: Center(child: Text('Error: $err'))),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPremiumMenuTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDestructive ? AppTheme.dangerColor : AppTheme.primaryColor;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isDestructive
            ? color.withOpacity(0.05)
            : Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(
            color: isDestructive
                ? color.withOpacity(0.3)
                : AppTheme.neutral200.withOpacity(isDark ? 0.1 : 0.4)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: isDestructive ? color : null,
                    ),
                  ),
                ),
                if (!isDestructive)
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: AppTheme.neutral400,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHero(BuildContext context, ProfileModel profile) {
    final cleanName = ClFormatters.memberName(profile.fullname);

    return SizedBox(
      height: 410,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ClHeroCover(
            height: 410,
            title: '',
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ClMainTopBar(
                    extraActions: [
                      ClIconButton(
                        icon: Icons.sync_rounded,
                        semanticLabel: 'Actualizar perfil',
                        onPressed: () async {
                          _isInit = false;
                          await ref
                              .read(profileProvider.notifier)
                              .fetchProfile(isBackgroundRefresh: true);
                          if (context.mounted) {
                            ToastAlerts.showSuccess(
                                context, 'Perfil actualizado');
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                    onCarnetTap: () => showClCarnetSheet(
                      context: context,
                      fullName: cleanName,
                      memberNumber: profile.entityid,
                      roleLabel: 'Socio titular',
                      qrWidget: QrImageView(
                        data: 'MEMBER:${profile.entityid}:${profile.id}',
                        version: QrVersions.auto,
                        size: 210,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: ClTokens.marginCompact),
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: _onEditPhoto,
                          child: Stack(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.35),
                                    width: 2.5,
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 44,
                                  backgroundColor: Colors.black.withValues(alpha: 0.4),
                                  backgroundImage: _getProfileImage(profile.profilePicture),
                                  child: profile.profilePicture == null
                                      ? Text(
                                          cleanName.isNotEmpty
                                              ? cleanName.substring(0, 1).toUpperCase()
                                              : 'S',
                                          style: const TextStyle(
                                            fontSize: 30,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.edit_rounded,
                                    color: Color(0xFF1D1B16),
                                    size: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          cleanName,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: Colors.white,
                                height: 1.15,
                              ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Socio titular · ${profile.entityid}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                        ),
                        const SizedBox(height: 12),
                        const ClStatusBadge(
                          label: 'Membresía activa',
                          variant: ClBadgeVariant.success,
                        ),
                      ],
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

  Widget _buildSmallQr(BuildContext context, ProfileModel profile) {
    final qrData = 'MEMBER:${profile.entityid}:${profile.id}';
    final String cleanName =
        profile.fullname.replaceFirst(RegExp(r'^\d+\s*'), '');

    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Hero(
                  tag: 'qr-code-hero',
                  flightShuttleBuilder: (flightContext, animation,
                      flightDirection, fromHeroContext, toHeroContext) {
                    return DefaultTextStyle(
                      style: DefaultTextStyle.of(toHeroContext).style,
                      child: toHeroContext.widget,
                    );
                  },
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 15,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          QrImageView(
                            data: qrData,
                            version: QrVersions.auto,
                            size: 250.0,
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.circle,
                              color: Colors.black,
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.circle,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'CARNET DIGITAL',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 2,
                                      color: AppTheme.neutral500,
                                    ),
                          ),
                          Text(
                            cleanName.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.neutral100,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.neutral200),
                            ),
                            child: Text(
                              'Socio: ${profile.entityid}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.neutral700,
                                  ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Utiliza este código para identificarte en temas relacionados con tu membresía.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.neutral500,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: -20,
                  right: -20,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.pop(context),
                      customBorder: const CircleBorder(),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close_rounded,
                            color: Colors.white, size: 24),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      child: Hero(
        tag: 'qr-code-hero',
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: QrImageView(
              data: qrData,
              version: QrVersions.auto,
              size: 56.0,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.circle,
                color: Colors.black,
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.circle,
                color: Colors.black,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountTab(
      BuildContext context, WidgetRef ref, ProfileModel profile) {
    final bool canEdit = profile.canEditSensitiveData;
    final currentMember = ref.watch(authProvider);
    final bool isTitularUser =
        profile.isTitular || (currentMember?.isTitular ?? false);
    final bool canManageFamily = profile.canManageFamily ||
        isTitularUser ||
        (currentMember?.hasPermission('manage_family') ?? false);
    final bool canViewAssociatedMembers =
        profile.associatedMembers.isNotEmpty ||
            canManageFamily ||
            (currentMember?.hasPermission('profile.associated_members') ??
                false);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppTheme.spacingLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.04),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.primaryColor.withOpacity(0.1)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.info_outline_rounded,
                      color: AppTheme.primaryColor, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cambio de Datos',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Si necesitas actualizar tus datos personales o fiscales, envíanos una solicitud y nos comunicaremos contigo para ayudarte.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white70
                              : AppTheme.neutral700,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.mark_email_read_outlined,
                            size: 18),
                        label: const Text('Solicitar Actualización de Datos'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () => _showUpdateDataModal(context, profile),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader(
              context, 'Datos Personales', Icons.person_outline_rounded),
          const SizedBox(height: 16),
          _buildCard(
            context,
            child: Column(
              children: [
                _buildInfoRow(
                    context,
                    'Correo electrónico',
                    profile.email ?? 'No registrado',
                    Icons.alternate_email_rounded),
                const Divider(height: 32),
                _buildInfoRow(
                    context,
                    'Teléfono',
                    profile.phone ?? 'No registrado',
                    Icons.phone_android_rounded),
              ],
            ),
          ),
          if (profile.associatedMembers.isNotEmpty &&
              canViewAssociatedMembers) ...[
            const SizedBox(height: 32),
            _buildSectionHeader(
                context, 'Tu Familia', Icons.people_outline_rounded),
            if (canManageFamily) ...[
              const SizedBox(height: 6),
              Text(
                'Toca un familiar para elegir qué puede consultar, inscribir o pagar desde su cuenta en la app.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
              ),
            ],
            const SizedBox(height: 16),
            ...profile.associatedMembers.map((member) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: canManageFamily
                      ? _buildFamilyMemberPermissions(
                          context, ref, member, isTitularUser)
                      : _buildAssociatedCard(context, member),
                )),
          ],
          const SizedBox(height: 32),
          _buildSectionHeader(
              context, 'Dirección Personal', Icons.location_on_outlined),
          const SizedBox(height: 16),
          _buildCard(
            context,
            child: Column(
              children: [
                _buildSensitiveField(
                  context,
                  'C.P.',
                  canEdit,
                  controller: _cpCtrl,
                  icon: Icons.markunread_mailbox_outlined,
                  helperText: 'Ingresa tu C.P. para autocompletar tu dirección',
                  suffixIcon: _isSearchingCp
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTheme.primaryColor)))
                      : null,
                ),
                const SizedBox(height: 16),
                _buildSensitiveField(context, 'Estado', canEdit,
                    controller: _estadoCtrl,
                    icon: Icons.map_rounded,
                    helperText: 'Autocompletado al ingresar el C.P.'),
                const SizedBox(height: 16),
                _buildSensitiveField(context, 'Ciudad o Municipio', canEdit,
                    controller: _ciudadCtrl,
                    icon: Icons.location_city_outlined,
                    helperText: 'Autocompletado al ingresar el C.P.'),
                const SizedBox(height: 16),
                _buildSensitiveField(context, 'Colonia', canEdit,
                    controller: _coloniaCtrl,
                    icon: Icons.holiday_village_outlined,
                    helperText: 'Autocompletado al ingresar el C.P.'),
                const SizedBox(height: 16),
                _buildSensitiveField(context, 'Calle', canEdit,
                    controller: _streetCtrl, icon: Icons.map_outlined),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                        child: _buildSensitiveField(
                            context, 'No. Exterior', canEdit,
                            controller: _extNumCtrl,
                            icon: Icons.numbers_rounded)),
                    const SizedBox(width: 16),
                    Expanded(
                        child: _buildSensitiveField(
                            context, 'No. Interior', canEdit,
                            controller: _intNumCtrl)),
                  ],
                ),
                if (canEdit) ...[
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _saveAddress(profile),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Guardar Dirección',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 32),
          _buildSectionHeader(
              context, 'Datos Fiscales', Icons.receipt_long_outlined),
          const SizedBox(height: 16),
          _buildCard(
            context,
            child: Column(
              children: [
                _buildSensitiveField(context, 'RFC', canEdit,
                    controller: _rfcCtrl, icon: Icons.badge_outlined),
                const SizedBox(height: 16),
                _buildSensitiveField(context, 'Razón Social', canEdit,
                    controller: _razonSocialCtrl, icon: Icons.business_rounded),
                const SizedBox(height: 16),
                _buildSensitiveField(
                  context,
                  'Régimen Fiscal',
                  canEdit,
                  controller: _regimenCtrl,
                  icon: Icons.account_balance_outlined,
                  onTap: () {
                    final catalogs = ref.read(satCatalogsProvider).value;
                    if (catalogs != null) {
                      final options = catalogs.regimenesFiscales
                          .map((e) => e.displayString)
                          .toList();
                      _showGenericSelector('Selecciona tu Régimen Fiscal',
                          options, _regimenCtrl, Icons.account_balance_rounded);
                    } else {
                      ToastAlerts.showWarning(
                          context, 'Cargando catálogos del SAT...');
                    }
                  },
                ),
                const SizedBox(height: 16),
                _buildSensitiveField(
                  context,
                  'Uso CFDI',
                  canEdit,
                  controller: _usoCfdiCtrl,
                  icon: Icons.receipt_long_outlined,
                  onTap: () {
                    final catalogs = ref.read(satCatalogsProvider).value;
                    if (catalogs != null) {
                      final options = catalogs.usosCfdi
                          .map((e) => e.displayString)
                          .toList();
                      _showGenericSelector('Selecciona el Uso de CFDI', options,
                          _usoCfdiCtrl, Icons.receipt_long_rounded);
                    } else {
                      ToastAlerts.showWarning(
                          context, 'Cargando catálogos del SAT...');
                    }
                  },
                ),
                const SizedBox(height: 24),
                Theme(
                  data: Theme.of(context)
                      .copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                    collapsedShape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                          color: AppTheme.neutral200.withOpacity(0.5)),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: AppTheme.primaryColor),
                    ),
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    collapsedBackgroundColor:
                        Theme.of(context).colorScheme.surface,
                    iconColor: AppTheme.primaryColor,
                    textColor: AppTheme.primaryColor,
                    title: const Text(
                      'Usar dirección fiscal diferente',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    initiallyExpanded: !_isSameAddress,
                    onExpansionChanged: canEdit
                        ? (expanded) {
                            setState(() => _isSameAddress = !expanded);
                          }
                        : null,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          children: [
                            _buildSensitiveField(
                              context,
                              'C.P. Fiscal',
                              canEdit,
                              controller: _fiscalCpCtrl,
                              icon: Icons.markunread_mailbox_outlined,
                              helperText: 'Ingresa tu C.P. para autocompletar',
                            ),
                            const SizedBox(height: 16),
                            _buildSensitiveField(
                                context, 'Estado Fiscal', canEdit,
                                controller: _fiscalEstadoCtrl,
                                icon: Icons.map_rounded),
                            const SizedBox(height: 16),
                            _buildSensitiveField(
                                context, 'Ciudad / Mpio. Fiscal', canEdit,
                                controller: _fiscalCiudadCtrl,
                                icon: Icons.location_city_outlined),
                            const SizedBox(height: 16),
                            _buildSensitiveField(
                                context, 'Colonia Fiscal', canEdit,
                                controller: _fiscalColoniaCtrl,
                                icon: Icons.holiday_village_outlined),
                            const SizedBox(height: 16),
                            _buildSensitiveField(
                                context, 'Calle Fiscal', canEdit,
                                controller: _fiscalStreetCtrl,
                                icon: Icons.map_outlined),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                    child: _buildSensitiveField(
                                        context, 'No. Exterior', canEdit,
                                        controller: _fiscalExtNumCtrl,
                                        icon: Icons.numbers_rounded)),
                                const SizedBox(width: 16),
                                Expanded(
                                    child: _buildSensitiveField(
                                        context, 'No. Interior', canEdit,
                                        controller: _fiscalIntNumCtrl)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (canEdit) ...[
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _saveFiscalData(profile),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Guardar Datos Fiscales',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 120), // Padding for island menu
        ],
      ),
    );
  }

  Widget _buildSettingsTab(
      BuildContext context, WidgetRef ref, ProfileModel profile) {
    final settings = profile.settings;
    final themeMode = ref.watch(themeProvider);
    final currentMember = ref.watch(authProvider);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppTheme.spacingLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
              context, 'Preferencias de la App', Icons.tune_rounded),
          const SizedBox(height: 16),
          _buildCard(
            context,
            child: Column(
              children: [
                _buildThemeSelector(
                  context,
                  currentMode: themeMode,
                  onChanged: (val) {
                    if (val != null) {
                      ref.read(themeProvider.notifier).setThemeMode(val);
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          _buildSectionHeader(
              context, 'Notificaciones', Icons.notifications_none_rounded),
          const SizedBox(height: 16),
          _buildCard(
            context,
            child: Column(
              children: [
                _buildConfigSwitch(
                  context,
                  title: 'Correo Electrónico',
                  subtitle: 'Avisos de eventos y estados de cuenta',
                  icon: Icons.email_outlined,
                  value: settings.emailNotifications,
                  onChanged: (val) {
                    ref.read(profileProvider.notifier).updateSettings(
                        settings.copyWith(emailNotifications: val));
                  },
                ),
                const Divider(height: 32),
                _buildConfigSwitch(
                  context,
                  title: 'Notificaciones Push',
                  subtitle: 'Alertas en tiempo real',
                  icon: Icons.notifications_active_outlined,
                  value: settings.pushNotifications,
                  onChanged: (val) {
                    ref.read(profileProvider.notifier).updateSettings(
                        settings.copyWith(pushNotifications: val));
                  },
                ),
                const Divider(height: 32),
                _buildConfigSwitch(
                  context,
                  title: 'Recordatorios de Clases',
                  subtitle: 'Avisos antes de iniciar tus actividades',
                  icon: Icons.calendar_today_rounded,
                  value: settings.classReminders,
                  onChanged: (val) {
                    ref
                        .read(profileProvider.notifier)
                        .updateSettings(settings.copyWith(classReminders: val));
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title, IconData icon,
      {bool requiresApproval = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      children: [
        Icon(icon, size: 20, color: AppTheme.primaryColor),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                color: isDark ? Colors.white70 : AppTheme.neutral700,
              ),
        ),
        if (requiresApproval) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppTheme.warningColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppTheme.warningColor.withOpacity(0.3)),
            ),
            child: const Text(
              'Requiere aprobación',
              style: TextStyle(
                  color: AppTheme.warningColor,
                  fontSize: 10,
                  fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSensitiveField(
    BuildContext context,
    String label,
    bool canEdit, {
    required TextEditingController controller,
    IconData? icon,
    Widget? suffixIcon,
    String? helperText,
    VoidCallback? onTap,
  }) {
    if (!canEdit) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon,
                    size: 16,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.5)),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.6),
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: EdgeInsets.only(left: icon != null ? 24.0 : 0.0),
            child: Text(
              controller.text.isEmpty ? 'No registrado' : controller.text,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
            ),
          ),
        ],
      );
    }

    return TextFormField(
      controller: controller,
      readOnly: !canEdit || onTap != null,
      onTap: canEdit ? onTap : null,
      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: canEdit
                ? null
                : Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.7),
          ),
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        helperStyle: helperText != null && helperText.contains('Autocompletado')
            ? const TextStyle(
                color: AppTheme.primaryColor, fontStyle: FontStyle.italic)
            : null,
        prefixIcon: icon != null
            ? Icon(icon,
                size: 20,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.5))
            : null,
        suffixIcon: suffixIcon ??
            (onTap != null && canEdit
                ? const Icon(Icons.arrow_drop_down_rounded)
                : null),
      ),
    );
  }

  Widget _buildPermissionSwitchRow(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isGranted,
    required ValueChanged<bool> onChanged,
    bool showDivider = true,
  }) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onChanged(!isGranted),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isGranted
                        ? cs.primary.withValues(alpha: 0.14)
                        : cs.surfaceContainerHighest.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: isGranted ? cs.primary : cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: tt.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: tt.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  value: isGranted,
                  activeThumbColor: cs.onPrimary,
                  activeTrackColor: cs.primary,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            indent: 60,
            endIndent: 12,
            color: cs.outlineVariant.withValues(alpha: 0.5),
          ),
      ],
    );
  }

  Widget _buildFamilyMemberPermissions(BuildContext context, WidgetRef ref,
      SubMemberModel member, bool isTitularUser) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final String rawClean =
        member.fullname.replaceFirst(RegExp(r'^\d+\s*'), '').trim();
    final String cleanName = ClFormatters.memberName(
        rawClean.isNotEmpty ? rawClean : '${member.firstName ?? ''} ${member.lastName ?? ''}'.trim());
    final bool isMinor = member.age != null && member.age! < 18;

    final List<String> metaParts = [
      if (member.memberType.trim().isNotEmpty) member.memberType.trim(),
      if (member.age != null)
        '${member.age} ${member.age == 1 ? 'año' : 'años'}',
      if (member.membershipNumber.trim().isNotEmpty)
        'Socio ${member.membershipNumber.trim()}',
    ];

    const trackedKeys = <String>{
      'activities.enroll',
      'activities.pay',
      'dashboard.agenda.view_all',
      'financial.view',
      'health.medical_data',
      'summer_course.enroll',
      'manage_family',
    };
    final Set<String> normalizedPerms = {...member.permissions};
    if (normalizedPerms.contains('finance.pay')) {
      normalizedPerms.add('activities.pay');
    }
    final int activeCount =
        normalizedPerms.where((k) => trackedKeys.contains(k)).length;

    Future<void> togglePerm(String key, bool val) async {
      try {
        await ref
            .read(profileProvider.notifier)
            .updateFamilyMemberPermission(member.id, key, val);
      } catch (e) {
        if (context.mounted) {
          ToastAlerts.showError(context, 'No se pudo guardar el permiso');
        }
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(AppTheme.borderRadiusGlobal),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          childrenPadding:
              const EdgeInsets.only(left: 12, right: 12, bottom: 14),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isMinor
                  ? Icons.sentiment_satisfied_alt_rounded
                  : Icons.person_outline_rounded,
              size: 22,
              color: cs.primary,
            ),
          ),
          title: Text(
            cleanName,
            style: tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  metaParts.join(' · '),
                  style: tt.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: activeCount > 0
                        ? cs.primary.withValues(alpha: 0.12)
                        : cs.surfaceContainerHighest.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    activeCount == 0
                        ? 'Sin permisos adicionales · Configurar'
                        : '$activeCount ${activeCount == 1 ? 'permiso activo' : 'permisos activos'} · Configurar',
                    style: tt.labelSmall?.copyWith(
                      color: activeCount > 0 ? cs.primary : cs.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          children: [
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  _buildPermissionSwitchRow(
                    context,
                    title: 'Inscribir actividades',
                    subtitle: 'Inscribirse a clases y actividades deportivas',
                    icon: Icons.sports_tennis_rounded,
                    isGranted: normalizedPerms.contains('activities.enroll'),
                    onChanged: (val) => togglePerm('activities.enroll', val),
                  ),
                  _buildPermissionSwitchRow(
                    context,
                    title: 'Pagos en la app',
                    subtitle: 'Pagar clases y planes con costo desde la app',
                    icon: Icons.credit_card_rounded,
                    isGranted: normalizedPerms.contains('activities.pay'),
                    onChanged: (val) => togglePerm('activities.pay', val),
                  ),
                  _buildPermissionSwitchRow(
                    context,
                    title: 'Agenda familiar',
                    subtitle:
                        'Ver las clases de toda la familia y cancelar lugares',
                    icon: Icons.calendar_month_outlined,
                    isGranted:
                        normalizedPerms.contains('dashboard.agenda.view_all'),
                    onChanged: (val) =>
                        togglePerm('dashboard.agenda.view_all', val),
                  ),
                  _buildPermissionSwitchRow(
                    context,
                    title: 'Saldos y pagos',
                    subtitle: 'Consultar estados de cuenta y movimientos',
                    icon: Icons.receipt_long_outlined,
                    isGranted: normalizedPerms.contains('financial.view'),
                    onChanged: (val) => togglePerm('financial.view', val),
                  ),
                  _buildPermissionSwitchRow(
                    context,
                    title: 'Salud y expediente',
                    subtitle: 'Consultar signos vitales y servicio médico',
                    icon: Icons.monitor_heart_outlined,
                    isGranted: normalizedPerms.contains('health.medical_data'),
                    onChanged: (val) => togglePerm('health.medical_data', val),
                  ),
                  _buildPermissionSwitchRow(
                    context,
                    title: 'Curso de verano',
                    subtitle: 'Registrar inscripciones en curso de verano',
                    icon: Icons.wb_sunny_outlined,
                    isGranted: normalizedPerms.contains('summer_course.enroll'),
                    showDivider: isTitularUser,
                    onChanged: (val) => togglePerm('summer_course.enroll', val),
                  ),
                  if (isTitularUser)
                    _buildPermissionSwitchRow(
                      context,
                      title: 'Administrador familiar',
                      subtitle:
                          'Puede gestionar los permisos de otros dependientes',
                      icon: Icons.family_restroom_rounded,
                      isGranted: normalizedPerms.contains('manage_family'),
                      showDivider: false,
                      onChanged: (val) => togglePerm('manage_family', val),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAssociatedCard(BuildContext context, SubMemberModel member) {
    final String cleanName =
        member.fullname.replaceFirst(RegExp(r'^\d+\s*'), '');
    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingMedium),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.borderRadiusMedium),
        border: Border.all(color: AppTheme.neutral200.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppTheme.neutral100,
            radius: 20,
            child: const Icon(Icons.person_rounded,
                color: AppTheme.neutral500, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cleanName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${member.memberType} • ID: ${member.membershipNumber}',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppTheme.neutral500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(BuildContext context,
      {required Widget child,
      EdgeInsetsGeometry padding =
          const EdgeInsets.all(AppTheme.spacingMedium)}) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.borderRadiusGlobal),
        border: Border.all(color: AppTheme.neutral200.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.01),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildInfoRow(
      BuildContext context, String label, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withOpacity(0.05),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: AppTheme.primaryColor, size: 18),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppTheme.neutral500,
                      fontWeight: FontWeight.w500,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      height: 1.4,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConfigSwitch(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.neutral500, size: 22),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(subtitle,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppTheme.neutral500)),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeColor: AppTheme.primaryColor,
        ),
      ],
    );
  }

  Widget _buildThemeSelector(
    BuildContext context, {
    required ThemeMode currentMode,
    required ValueChanged<ThemeMode?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
                currentMode == ThemeMode.dark
                    ? Icons.dark_mode_outlined
                    : currentMode == ThemeMode.light
                        ? Icons.light_mode_outlined
                        : Icons.brightness_auto_outlined,
                color: AppTheme.neutral500,
                size: 22),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Tema de la Aplicación',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  Text('Selecciona la apariencia',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppTheme.neutral500)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          height: 48,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppTheme.neutral100.withOpacity(
                Theme.of(context).brightness == Brightness.dark ? 0.1 : 1),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              _buildThemeOption(
                context,
                title: 'Claro',
                icon: Icons.light_mode_outlined,
                mode: ThemeMode.light,
                currentMode: currentMode,
                onTap: () => onChanged(ThemeMode.light),
              ),
              _buildThemeOption(
                context,
                title: 'Oscuro',
                icon: Icons.dark_mode_outlined,
                mode: ThemeMode.dark,
                currentMode: currentMode,
                onTap: () => onChanged(ThemeMode.dark),
              ),
              _buildThemeOption(
                context,
                title: 'Auto',
                icon: Icons.phone_iphone_rounded,
                mode: ThemeMode.system,
                currentMode: currentMode,
                onTap: () => onChanged(ThemeMode.system),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildThemeOption(
    BuildContext context, {
    required String title,
    required IconData icon,
    required ThemeMode mode,
    required ThemeMode currentMode,
    required VoidCallback onTap,
  }) {
    final isSelected = mode == currentMode;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected
                      ? Colors.white
                      : (Theme.of(context).brightness == Brightness.dark
                          ? Colors.white70
                          : AppTheme.neutral600),
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    color: isSelected
                        ? Colors.white
                        : (Theme.of(context).brightness == Brightness.dark
                            ? Colors.white70
                            : AppTheme.neutral600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBeneficiariesTab(BuildContext context, ProfileModel profile) {
    final beneficiaries = profile.legalBeneficiaries;
    final family =
        profile.associatedMembers.where((m) => m.id != profile.id).toList();

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppTheme.spacingLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
              context, 'Beneficiarios Legales', Icons.family_restroom_rounded),
          const SizedBox(height: 16),
          const Text(
              'Próximamente podrás registrar tus beneficiarios legales a través de esta aplicación.'),
          const SizedBox(height: 16),
          /*
          _buildCard(
            context,
            child: Column(
              children: [
                if (beneficiaries.isEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Text('No has asignado ningún beneficiario legal.'),
                  )
                ] else ...[
                  for (var i = 0; i < beneficiaries.length; i++) ...[
                    if (i > 0) const Divider(height: 0),
                    ListTile(
                      leading: const Icon(Icons.person, color: AppTheme.primaryColor),
                      title: Text(
                        family.firstWhere(
                          (m) => m.id == beneficiaries[i]['beneficiary_socio_id'].toString(),
                          orElse: () => SubMemberModel(id: '', fullname: 'Miembro desconocido', membershipNumber: '', memberType: ''),
                        ).fullname,
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: AppTheme.dangerColor),
                        onPressed: () => _removeBeneficiary(beneficiaries[i]['id']),
                      ),
                    ),
                  ],
                ],
                if (beneficiaries.length < 3) ...[
                  const Divider(height: 0),
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Asignar Beneficiario'),
                        onPressed: family.isEmpty ? null : () => _showAddBeneficiaryDialog(context, family, beneficiaries),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ]
              ],
            ),
          ),
          */
          const SizedBox(height: 120),
        ],
      ),
    );
  }

  void _showUpdateDataModal(BuildContext context, ProfileModel profile) {
    String selectedRequest = 'Cambio de dirección';
    final detailsController = TextEditingController();
    bool isSending = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(builder: (context, setModalState) {
          return Container(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              left: 24,
              right: 24,
              top: 24,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Actualización de Datos',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryColor,
                          ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                    'Selecciona el tipo de actualización que necesitas:'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedRequest,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: 'Cambio de dirección',
                        child: Text('Cambio de dirección')),
                    DropdownMenuItem(
                        value: 'Actualización de RFC / Datos Fiscales',
                        child: Text('Actualización de RFC / Datos Fiscales')),
                    DropdownMenuItem(
                        value: 'Cambio de correo electrónico',
                        child: Text('Cambio de correo electrónico')),
                    DropdownMenuItem(
                        value: 'Cambio de número de teléfono',
                        child: Text('Cambio de número de teléfono')),
                    DropdownMenuItem(value: 'Otro', child: Text('Otro')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() => selectedRequest = val);
                    }
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: detailsController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: 'Detalles de la solicitud',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    hintText:
                        'Describe brevemente qué datos necesitas cambiar...',
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: isSending
                        ? null
                        : () async {
                            if (detailsController.text.trim().isEmpty) {
                              ToastAlerts.showWarning(context,
                                  'Por favor ingresa los detalles de tu solicitud.');
                              return;
                            }

                            setModalState(() => isSending = true);

                            final success =
                                await ResendService.sendUpdateRequest(
                              memberName: profile.fullname,
                              memberPhone: profile.phone ?? 'No registrado',
                              membershipNumber: profile.entityid,
                              requestType: selectedRequest,
                              details: detailsController.text.trim(),
                              memberEmail: profile.email ?? 'No registrado',
                              dio: ref.read(apiClientNotifierProvider).dio,
                            );

                            setModalState(() => isSending = false);

                            if (context.mounted) {
                              Navigator.pop(context);
                              if (success) {
                                ToastAlerts.showSuccess(context,
                                    'Solicitud enviada correctamente. Nos comunicaremos contigo pronto.');
                              } else {
                                ToastAlerts.showError(context,
                                    'Ocurrió un error al enviar la solicitud. Intenta más tarde.');
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: isSending
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : const Text('Enviar Solicitud',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  void _showAddBeneficiaryDialog(BuildContext context,
      List<SubMemberModel> family, List<dynamic> currentBeneficiaries) {
    final availableFamily = family.where((f) {
      return !currentBeneficiaries
          .any((b) => b['beneficiary_socio_id'].toString() == f.id);
    }).toList();

    if (availableFamily.isEmpty) {
      ToastAlerts.showWarning(
          context, 'No hay más miembros de familia disponibles para asignar.');
      return;
    }

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Asignar Beneficiario'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: availableFamily.length,
              itemBuilder: (context, index) {
                final member = availableFamily[index];
                return ListTile(
                  title: Text(member.fullname),
                  subtitle: Text(member.memberType),
                  onTap: () {
                    Navigator.pop(context);
                    _addBeneficiary(member.id);
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addBeneficiary(String id) async {
    try {
      await ref.read(profileProvider.notifier).addBeneficiary(id);
      if (mounted) {
        ToastAlerts.showSuccess(context, 'Beneficiario asignado');
      }
    } catch (e) {
      if (mounted) {
        ToastAlerts.showError(context, 'Error: $e');
      }
    }
  }

  Future<void> _removeBeneficiary(dynamic id) async {
    try {
      await ref
          .read(profileProvider.notifier)
          .removeBeneficiary(int.parse(id.toString()));
      if (mounted) {
        ToastAlerts.showSuccess(context, 'Beneficiario removido');
      }
    } catch (e) {
      if (mounted) {
        ToastAlerts.showError(context, 'Error: $e');
      }
    }
  }

  Widget _buildVehiclesTab(BuildContext context, ProfileModel profile) {
    final bool isSpecial =
        [1, 2, 3, 6, 10].contains(profile.patrimonialConditionId);
    final vehicles = profile.vehicles;

    if (isSpecial) {
      final access1Vehicles =
          vehicles.where((v) => v['access_number'] == 1).toList();
      final access2Vehicles =
          vehicles.where((v) => v['access_number'] == 2).toList();

      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppTheme.spacingLarge),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
                context, 'Placas Autorizadas', Icons.directions_car_rounded),
            const SizedBox(height: 16),
            const Text(
                'Registro informativo: Incluye 2 accesos de hasta 5 autos cada uno.\nImportante: Solo 1 auto por acceso puede ingresar al mismo tiempo.'),
            const SizedBox(height: 16),
            _buildAccessSection(
                context, 'Placas registradas (Acceso 1)', access1Vehicles, 1),
            const SizedBox(height: 24),
            _buildAccessSection(
                context, 'Placas registradas (Acceso 2)', access2Vehicles, 2),
            const SizedBox(height: 32),
            _buildParkingDisclaimer(),
            const SizedBox(height: 120),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppTheme.spacingLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
              context, 'Placas Autorizadas', Icons.directions_car_rounded),
          const SizedBox(height: 16),
          const Text(
              'Vehículos registrados para acceso al estacionamiento (máximo 5). Solo 1 puede estar en el estacionamiento a la vez.'),
          const SizedBox(height: 16),
          _buildCard(
            context,
            child: Column(
              children: [
                if (vehicles.isEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Text('No has registrado ningún vehículo.'),
                  )
                ] else ...[
                  for (var i = 0; i < vehicles.length; i++) ...[
                    if (i > 0) const Divider(height: 0),
                    _buildVehicleTile(context, vehicles[i]),
                  ],
                ],
                if (vehicles.length < 5) ...[
                  const Divider(height: 0),
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Registrar Vehículo'),
                        onPressed: () => _showVehicleDialog(context, null),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ]
              ],
            ),
          ),
          const SizedBox(height: 120),
        ],
      ),
    );
  }

  Widget _buildAccessSection(BuildContext context, String title,
      List<dynamic> accessVehicles, int accessNumber) {
    return _buildCard(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                Text(
                  '${accessVehicles.length} / 5',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: accessVehicles.length >= 5
                        ? AppTheme.dangerColor
                        : AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 0),
          if (accessVehicles.isEmpty) ...[
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text('No hay vehículos en este acceso.'),
            )
          ] else ...[
            for (var i = 0; i < accessVehicles.length; i++) ...[
              if (i > 0) const Divider(height: 0),
              _buildVehicleTile(context, accessVehicles[i]),
            ],
          ],
          if (accessVehicles.length < 5) ...[
            const Divider(height: 0),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Registrar Vehículo'),
                  onPressed: () => _showVehicleDialog(context, null,
                      accessNumber: accessNumber),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'Nota: Solo podrá estar dentro del estacionamiento 1 auto de este grupo a la vez.',
                style: TextStyle(fontSize: 12, color: AppTheme.neutral500),
                textAlign: TextAlign.center,
              ),
            ),
          ]
        ],
      ),
    );
  }

  Widget _buildVehicleTile(BuildContext context, dynamic vehicle) {
    return ListTile(
      leading: Icon(Icons.directions_car,
          color: vehicle['is_in_parking'] == true
              ? AppTheme.successColor
              : AppTheme.primaryColor),
      title: Text('Placas: ${vehicle['plates'] ?? ''}'),
      subtitle:
          Text('${vehicle['make'] ?? ''} ${vehicle['model'] ?? ''}'.trim()),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (vehicle['is_in_parking'] == true)
            const Tooltip(
                message: 'En estacionamiento',
                child: Icon(Icons.local_parking, color: AppTheme.successColor)),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _showVehicleDialog(context, vehicle,
                accessNumber: vehicle['access_number'] ?? 1),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppTheme.dangerColor),
            onPressed: () => _disableVehicle(vehicle['id']),
          ),
        ],
      ),
    );
  }

  Widget _buildParkingDisclaimer() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey[850]
            : AppTheme.neutral100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.neutral300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Al registrar tus vehículos declaras aceptar el reglamento y condiciones.',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Causas principales de pérdida de accesos:\n'
            '• Mal uso, alteración o falsificación del registro de placas.\n'
            '• Permitir el ingreso simultáneo de 2 o más autos usando el mismo acceso.\n'
            '• Incumplimiento general de las disposiciones de estacionamiento.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () async {
              final Uri url = Uri.parse(
                  'https://registro-vehicular.centrolibanes.org.mx/files/REGLAMENTO_ESTACIONAMIENTO.pdf');
              if (!await launchUrl(url)) {
                if (mounted)
                  ToastAlerts.showError(context, 'No se pudo abrir el enlace');
              }
            },
            child: const Text(
              'Consulta el reglamento completo AQUÍ.',
              style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.primaryColor,
                  decoration: TextDecoration.underline),
            ),
          ),
        ],
      ),
    );
  }

  void _showVehicleDialog(BuildContext context, Map<String, dynamic>? vehicle,
      {int accessNumber = 1}) {
    final isEditing = vehicle != null;
    final platesCtrl =
        TextEditingController(text: vehicle?['plates']?.toString() ?? '');
    final makeCtrl =
        TextEditingController(text: vehicle?['make']?.toString() ?? '');
    final modelCtrl =
        TextEditingController(text: vehicle?['model']?.toString() ?? '');
    final colorCtrl =
        TextEditingController(text: vehicle?['color']?.toString() ?? '');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(builder: (context, setState) {
          final bottomPadding = MediaQuery.of(context).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottomPadding),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEditing ? 'Editar Vehículo' : 'Registrar Vehículo',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                      controller: platesCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Placas *', border: OutlineInputBorder())),
                  const SizedBox(height: 16),
                  TextField(
                      controller: makeCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Marca', border: OutlineInputBorder())),
                  const SizedBox(height: 16),
                  TextField(
                      controller: modelCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Modelo', border: OutlineInputBorder())),
                  const SizedBox(height: 16),
                  TextField(
                      controller: colorCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Color', border: OutlineInputBorder())),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancelar'),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            final plates = platesCtrl.text.trim();
                            if (plates.isEmpty) {
                              ToastAlerts.showWarning(
                                  context, 'Las placas son obligatorias');
                              return;
                            }
                            final data = {
                              'plates': plates,
                              'make': makeCtrl.text.trim(),
                              'model': modelCtrl.text.trim(),
                              'color': colorCtrl.text.trim(),
                              'access_number': isEditing
                                  ? (vehicle['access_number'] ?? accessNumber)
                                  : accessNumber,
                            };
                            Navigator.pop(context);
                            if (isEditing) {
                              _editVehicle(vehicle['id'], data);
                            } else {
                              _addVehicle(data);
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Guardar'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  Future<void> _addVehicle(Map<String, dynamic> data) async {
    try {
      await ref.read(profileProvider.notifier).addVehicle(data);
      if (mounted) {
        ToastAlerts.showSuccess(context, 'Vehículo registrado');
      }
    } catch (e) {
      if (mounted) {
        ToastAlerts.showError(context, 'Error: $e');
      }
    }
  }

  Future<void> _editVehicle(dynamic id, Map<String, dynamic> data) async {
    try {
      await ref
          .read(profileProvider.notifier)
          .editVehicle(int.parse(id.toString()), data);
      if (mounted) {
        ToastAlerts.showSuccess(context, 'Vehículo actualizado');
      }
    } catch (e) {
      if (mounted) {
        ToastAlerts.showError(context, 'Error: $e');
      }
    }
  }

  Future<void> _disableVehicle(dynamic id) async {
    try {
      await ref
          .read(profileProvider.notifier)
          .disableVehicle(int.parse(id.toString()));
      if (mounted) {
        ToastAlerts.showSuccess(context, 'Vehículo removido');
      }
    } catch (e) {
      if (mounted) {
        ToastAlerts.showError(context, 'Error: $e');
      }
    }
  }

  Widget _buildFinancesTab(
      BuildContext context, WidgetRef ref, ProfileModel profile) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final paymentsAsync = ref.watch(userPaymentsProvider);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: paymentsAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppTheme.primaryColor)),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (data) {
          final pendingBalance = data['pending_balance'] ?? 0;
          final nextCharge = data['next_charge_amount'] ?? 0;
          final dueMonths = data['due_months'] ?? 0;
          final paymentFrequency = data['payment_frequency'] as String?;
          final membershipStatus =
              data['membership_status'] as String? ?? 'Activa';

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Resumen Financiero',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5),
              ),
              const SizedBox(height: 6),
              Text(
                'Saldo actual, transacciones y estado de cuenta',
                style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.6),
                    fontSize: 13,
                    fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: _buildFinanceCard(
                      context,
                      icon: Icons.account_balance_wallet_rounded,
                      title: 'Saldo Pendiente',
                      value:
                          NumberFormat.currency(symbol: '\$', decimalDigits: 0)
                              .format(pendingBalance),
                      isPrimary: pendingBalance > 0,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildFinanceCard(
                      context,
                      icon: Icons.verified_user_rounded,
                      title: 'Membresía',
                      value: membershipStatus,
                      isStatus: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              StatefulBuilder(
                builder: (context, setLocalState) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Custom Tabs Toggle
                      Container(
                        decoration: BoxDecoration(
                          color: isDark ? AppTheme.neutral800 : AppTheme.neutral200,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: AnimatedAlign(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOutCubic,
                                alignment: _financeTabIndex == 0 ? Alignment.centerLeft : Alignment.centerRight,
                                child: FractionallySizedBox(
                                  widthFactor: 0.5,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isDark ? AppTheme.neutral700 : AppTheme.surfaceColor,
                                      borderRadius: BorderRadius.circular(26),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.05),
                                          blurRadius: 5,
                                          offset: const Offset(0, 2),
                                        )
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => setLocalState(() { _financeTabIndex = 0; _selectedFinanceMonth = 'auto'; }),
                                    behavior: HitTestBehavior.opaque,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      child: Center(
                                        child: AnimatedDefaultTextStyle(
                                          duration: const Duration(milliseconds: 200),
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontWeight: FontWeight.bold,
                                            color: _financeTabIndex == 0
                                                ? Theme.of(context).colorScheme.onSurface
                                                : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                          ),
                                          child: const Text('Pendientes'),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => setLocalState(() { _financeTabIndex = 1; _selectedFinanceMonth = 'auto'; }),
                                    behavior: HitTestBehavior.opaque,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      child: Center(
                                        child: AnimatedDefaultTextStyle(
                                          duration: const Duration(milliseconds: 200),
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontWeight: FontWeight.bold,
                                            color: _financeTabIndex == 1
                                                ? Theme.of(context).colorScheme.onSurface
                                                : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                          ),
                                          child: const Text('Historial'),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      Builder(builder: (context) {
                      // Prepare filtered and sorted history
                      final List rawHistory = data["history"] as List;
                      final now = DateTime.now();
                      final currentYearKey = now.year.toString();
                      
                      final Set<String> rawYearsSet = {};
                      bool hasOverdue = false;
                      final bool isPendingTab = _financeTabIndex == 0;

                      for (final h in rawHistory) {
                        final st = (h['status'] ?? '').toString().toLowerCase();
                        final bool matchesTab = isPendingTab
                            ? (st == 'pending' || st == 'overdue')
                            : (st == 'paid');
                        if (matchesTab) {
                          if (isPendingTab && st == 'overdue') hasOverdue = true;
                          final date = DateTime.tryParse(h["trandate"]?.toString() ?? "");
                          if (date != null) {
                            rawYearsSet.add(date.year.toString());
                          }
                        }
                      }
                      
                      // Add all years directly
                      final Set<String> finalChipsSet = {currentYearKey};
                      finalChipsSet.addAll(rawYearsSet);
                      
                      final List<String> availableYears = finalChipsSet.toList()..sort();
                      
                      String activeFilter = _selectedFinanceMonth;
                      if (activeFilter == 'auto' || activeFilter.contains('-')) { // if it contained a month like 2026-08, reset it
                        activeFilter = hasOverdue ? 'Atrasados' : currentYearKey;
                      }

                      bool hasItemsInFilter(String mKey) {
                        return rawHistory.any((h) {
                          final st = (h['status'] ?? '').toString().toLowerCase();
                          final bool matchesTab = isPendingTab
                              ? (st == 'pending' || st == 'overdue')
                              : (st == 'paid');
                          if (matchesTab) {
                            final date = DateTime.tryParse(h["trandate"]?.toString() ?? "");
                            if (date != null) {
                              return date.year.toString() == mKey;
                            }
                          }
                          return false;
                        });
                      }

                      final List historyList = rawHistory.where((h) {
                        final st = (h['status'] ?? '').toString().toLowerCase();
                        final bool matchesTab = isPendingTab
                            ? (st == 'pending' || st == 'overdue')
                            : (st == 'paid');
                        if (!matchesTab) return false;

                        if (activeFilter == 'Atrasados') {
                          return isPendingTab && st == 'overdue';
                        } else {
                          final date = DateTime.tryParse(h["trandate"]?.toString() ?? "");
                          if (date != null) {
                            return date.year.toString() == activeFilter;
                          }
                          return false;
                        }
                      }).toList();
                      if (_financeSearchQuery.isNotEmpty) {
                        final query = _financeSearchQuery.toLowerCase();
                        historyList.retainWhere((h) {
                          final name = (h["trandisplayname"] ?? "").toString().toLowerCase();
                          final memo = (h["memo"] ?? "").toString().toLowerCase();
                          return name.contains(query) || memo.contains(query);
                        });
                      }
                      historyList.sort((a, b) {
                        final dateA = DateTime.tryParse(a["trandate"]?.toString() ?? "") ?? DateTime(1970);
                        final dateB = DateTime.tryParse(b["trandate"]?.toString() ?? "") ?? DateTime(1970);
                        return _financeSortDateAscending ? dateA.compareTo(dateB) : dateB.compareTo(dateA);
                      });

                      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      // Search Bar UI
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 24),
                              decoration: BoxDecoration(
                                color: isDark ? AppTheme.neutral800 : AppTheme.neutral100,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: TextField(
                                controller: _financeSearchController,
                                decoration: InputDecoration(
                                  hintText: "Buscar por orden, concepto o nota...",
                                  prefixIcon: Icon(Icons.search, color: AppTheme.neutral500),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                ),
                                onChanged: (val) {
                                  setLocalState(() => _financeSearchQuery = val);
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            margin: const EdgeInsets.only(bottom: 24),
                            decoration: BoxDecoration(
                              color: isDark ? AppTheme.neutral800 : AppTheme.neutral100,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: IconButton(
                              tooltip: 'Invertir orden de fecha',
                              icon: Icon(
                                _financeSortDateAscending ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                color: AppTheme.neutral500,
                              ),
                              onPressed: () {
                                setLocalState(() {
                                  _financeSortDateAscending = !_financeSortDateAscending;
                                });
                              },
                            ),
                          ),
                        ],
                      ),

                      Container(
                        height: 40,
                        margin: const EdgeInsets.only(bottom: 24),
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            if (hasOverdue)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  showCheckmark: false,
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                  side: BorderSide.none,
                                  label: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text('Vencidos', style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: activeFilter == 'Atrasados' ? (isDark ? Colors.white : AppTheme.dangerColor) : AppTheme.neutral500,
                                      )),
                                      const SizedBox(width: 6),
                                      const CircleAvatar(backgroundColor: AppTheme.dangerColor, radius: 4),
                                    ],
                                  ),
                                  selected: activeFilter == 'Atrasados',
                                  onSelected: (val) {
                                    if (val) setLocalState(() => _selectedFinanceMonth = 'Atrasados');
                                  },
                                  selectedColor: AppTheme.dangerColor.withValues(alpha: isDark ? 0.3 : 0.15),
                                  backgroundColor: isDark ? AppTheme.neutral800 : AppTheme.neutral100,
                                ),
                              ),
                            ...availableYears.map((yKey) {
                              String chipLabel = 'Año $yKey';
                              
                              final bool hasItems = hasItemsInFilter(yKey);
                              final Color indicatorColor = isPendingTab ? AppTheme.warningColor : AppTheme.successColor;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  showCheckmark: false,
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                  side: BorderSide.none,
                                  label: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(chipLabel, style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: activeFilter == yKey ? (isDark ? Colors.white : AppTheme.neutral800) : AppTheme.neutral500,
                                      )),
                                      if (hasItems) ...[
                                        const SizedBox(width: 6),
                                        CircleAvatar(backgroundColor: indicatorColor, radius: 4),
                                      ]
                                    ],
                                  ),
                                  selected: activeFilter == yKey,
                                  onSelected: (val) {
                                    if (val) setLocalState(() => _selectedFinanceMonth = yKey);
                                  },
                                  selectedColor: isPendingTab 
                                      ? AppTheme.warningColor.withValues(alpha: isDark ? 0.3 : 0.2)
                                      : AppTheme.successColor.withValues(alpha: isDark ? 0.3 : 0.15),
                                  backgroundColor: isDark ? AppTheme.neutral800 : AppTheme.neutral100,
                                ),
                              );
                            }).toList(),
                          ],
                        ),
                      ),

                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 600),
                        reverseDuration: const Duration(milliseconds: 400),
                        transitionBuilder: (Widget child, Animation<double> animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0.1, 0),
                                end: Offset.zero,
                              ).animate(CurvedAnimation(
                                parent: animation,
                                curve: Curves.fastOutSlowIn,
                              )),
                              child: child,
                            ),
                          );
                        },
                        child: _financeTabIndex == 0
                            ? Column(
                                key: const ValueKey('pendientes'),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (!historyList.any((h) => h['status'] == 'pending' || h['status'] == 'overdue'))
                                    Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(24.0),
                                        child: Text('No hay saldos pendientes 🎉',
                                            style: TextStyle(color: AppTheme.neutral500.withOpacity(0.8))),
                                      ),
                                    )
                                  else ...[
                                    // Vencidas
                                    if (historyList.any((h) => h['status'] == 'overdue')) ...[
                                      const Text(
                                        'Órdenes Vencidas',
                                        style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: -0.5,
                                            color: AppTheme.dangerColor),
                                      ),
                                      const SizedBox(height: 16),
                                      ...(historyList
                                          .where((h) => h['status'] == 'overdue')
                                          .map((h) => _buildOrderTile(context, h, isDark, true))),
                                      const SizedBox(height: 16),
                                    ],
          
                                    // Pendientes
                                    if (historyList.any((h) => h['status'] == 'pending')) ...[
                                      const Text(
                                        'Ordenes próximas',
                                        style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: -0.5,
                                            color: AppTheme.warningColor),
                                      ),
                                      const SizedBox(height: 16),
                                      ...(historyList
                                          .where((h) => h['status'] == 'pending')
                                          .map((h) => _buildOrderTile(context, h, isDark, false))),
                                      const SizedBox(height: 16),
                                    ],
                                  ],
                                ],
                              )
                            : Column(
                                key: const ValueKey('historial'),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (historyList.isEmpty)
                                    Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(24.0),
                                        child: Text('Aún no tienes historial',
                                            style: TextStyle(color: AppTheme.neutral500.withOpacity(0.8))),
                                      ),
                                    )
                                  else ...[
                                    const Text(
                                      'Historial Completo',
                                      style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: -0.5),
                                    ),
                                    const SizedBox(height: 16),
                                    ...(historyList.map((h) =>
                                        _buildOrderTile(context, h, isDark, h['status'] == 'overdue'))),
                                    const SizedBox(height: 16),
                                  ]
                                ],
                              ),
                      )
                    ]);
                  }),
                  ],
                  );
                },
              ),
              const SizedBox(height: 120),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFinanceCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
    bool isStatus = false,
    bool isPrimary = false,
    bool fullWidth = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: AppTheme.neutral200.withOpacity(isDark ? 0.1 : 0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isPrimary
                  ? AppTheme.vibrantGold.withOpacity(0.15)
                  : AppTheme.primaryColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon,
                color: isPrimary ? AppTheme.vibrantGold : AppTheme.primaryColor,
                size: 28),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 8),
          if (isStatus)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: value.toLowerCase() == 'ausente'
                    ? AppTheme.warningColor
                    : AppTheme.successColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(value,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
            )
          else
            Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: isPrimary
                    ? AppTheme.vibrantGold
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOrderTile(
      BuildContext context, dynamic h, bool isDark, bool isOverdue) {
    String formattedDate = '';
    if (h['trandate'] != null) {
      try {
        final d = DateTime.parse(h['trandate'].toString()).toLocal();
        const months = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
        final hh = d.hour.toString().padLeft(2, '0');
        final mm = d.minute.toString().padLeft(2, '0');
        final hasRealTime = !(d.hour == 0 && d.minute == 0 && d.second == 0);
        formattedDate = hasRealTime
            ? '${d.day} de ${months[d.month - 1]} del ${d.year} · $hh:$mm'
            : '${d.day} de ${months[d.month - 1]} del ${d.year}';
      } catch (_) {
        formattedDate = h['trandate'].toString().split(' ')[0];
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isOverdue
            ? AppTheme.dangerColor.withValues(alpha: isDark ? 0.05 : 0.05)
            : (h['status'] == 'pending'
                ? AppTheme.warningColor.withValues(alpha: isDark ? 0.05 : 0.05)
                : (isDark ? AppTheme.neutral900 : AppTheme.surfaceColor)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isOverdue
              ? AppTheme.dangerColor.withOpacity(isDark ? 0.3 : 0.6)
              : (h['status'] == 'pending'
                  ? AppTheme.warningColor.withOpacity(isDark ? 0.3 : 0.6)
                  : (isDark ? AppTheme.neutral800 : AppTheme.neutral200)),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isOverdue
                  ? AppTheme.dangerColor.withOpacity(0.1)
                  : (h['status'] == 'pending'
                      ? AppTheme.warningColor.withOpacity(0.1)
                      : AppTheme.successColor.withOpacity(0.1)),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isOverdue
                  ? Icons.warning_rounded
                  : (h['status'] == 'pending'
                      ? Icons.access_time_filled_rounded
                      : Icons.check_circle_rounded),
              color: isOverdue
                  ? AppTheme.dangerColor
                  : (h['status'] == 'pending'
                      ? AppTheme.warningColor
                      : AppTheme.successColor),
              size: 20,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  h['trandisplayname'] ?? 'Movimiento',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  (h['memo'] ?? '')
                      .toString()
                      .replaceAll('_', ' ')
                      .toUpperCase(),
                  style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.neutral500.withOpacity(0.8),
                      fontWeight: FontWeight.bold),
                ),
                if (formattedDate.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    formattedDate,
                    style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.neutral500.withOpacity(0.6),
                        fontWeight: FontWeight.w500),
                  ),
                ]
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            NumberFormat.currency(symbol: '\$', decimalDigits: 0)
                .format(h['total'] ?? 0),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          ),
        ],
      ),
    );
  }
}

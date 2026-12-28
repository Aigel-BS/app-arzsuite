import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/cl_formatters.dart';
import '../../../core/widgets/cl_components.dart';
import '../../../core/widgets/toast_alerts.dart';

/// Muestra el Pase QR oficial de Acceso a Cancha (`qr_token` `CLI-...`)
/// compatible 100% con el Escáner Público del profesor (`/clinica-scan/{scanner_token}`).
Future<void> showClinicQrPassSheet({
  required BuildContext context,
  required String clinicName,
  required int cycleNumber,
  required String qrToken,
  required String studentName,
  String? memberNumber,
  String? scheduleSummary,
  String? locationSummary,
  String? periodLabel,
  int attendancesCount = 0,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: true,
    enableDrag: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      final cs = Theme.of(sheetCtx).colorScheme;
      final tt = Theme.of(sheetCtx).textTheme;
      final cleanClinic = ClFormatters.activityName(clinicName);
      final cleanStudent = ClFormatters.memberName(
        studentName.replaceFirst(RegExp(r'^\d+\s*'), '').trim(),
      );

      return ClSwipeDownDismissible(
        child: Container(
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(ClTokens.radiusExtraLarge),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            ClTokens.marginCompact,
            ClTokens.space3,
            ClTokens.marginCompact,
            MediaQuery.of(sheetCtx).padding.bottom + ClTokens.space6,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: ClTokens.space5),
                Row(
                  children: [
                    ClStatusBadge(
                      label: 'Clínica · Ciclo $cycleNumber',
                      variant: ClBadgeVariant.success,
                      icon: Icons.verified_rounded,
                    ),
                    const Spacer(),
                    if (attendancesCount > 0)
                      ClStatusBadge(
                        label: attendancesCount == 1
                            ? '1 asistencia'
                            : '$attendancesCount asistencias',
                        variant: ClBadgeVariant.neutral,
                        icon: Icons.how_to_reg_rounded,
                      ),
                  ],
                ),
                const SizedBox(height: ClTokens.space3),
                Text(
                  cleanClinic,
                  style: tt.headlineSmall?.copyWith(color: cs.onSurface),
                ),
                if (periodLabel != null && periodLabel.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    periodLabel,
                    style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: ClTokens.space5),
                ClCard(
                  padding: const EdgeInsets.all(ClTokens.space6),
                  child: Column(
                    children: [
                      Text(
                        'PASE DE ACCESO A CANCHA',
                        style: sheetCtx.clType.eyebrow.copyWith(
                          color: sheetCtx.clColors.accent,
                        ),
                      ),
                      const SizedBox(height: ClTokens.space4),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius:
                              BorderRadius.circular(ClTokens.radiusLarge),
                          border: Border.all(color: cs.outlineVariant),
                        ),
                        child: QrImageView(
                          data: qrToken,
                          version: QrVersions.auto,
                          size: 210,
                          padding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(height: ClTokens.space4),
                      Text(
                        cleanStudent,
                        textAlign: TextAlign.center,
                        style: tt.titleMedium?.copyWith(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (memberNumber != null &&
                          memberNumber.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Socio #$memberNumber',
                          style: tt.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                      if (scheduleSummary != null &&
                          scheduleSummary.isNotEmpty) ...[
                        const SizedBox(height: ClTokens.space3),
                        Text(
                          scheduleSummary,
                          textAlign: TextAlign.center,
                          style: tt.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                      if (locationSummary != null &&
                          locationSummary.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          locationSummary,
                          textAlign: TextAlign.center,
                          style: tt.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                      const SizedBox(height: ClTokens.space4),
                      InkWell(
                        borderRadius:
                            BorderRadius.circular(ClTokens.radiusFull),
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: qrToken));
                          ToastAlerts.showSuccess(
                            sheetCtx,
                            'Código de pase copiado al portapapeles.',
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ClTokens.space4,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHigh,
                            borderRadius:
                                BorderRadius.circular(ClTokens.radiusFull),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  qrToken,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tt.labelSmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.copy_rounded,
                                size: 14,
                                color: cs.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: ClTokens.space4),
                Text(
                  'Muestra este código QR a tu profesor al llegar a la clínica para registrar tu asistencia.',
                  textAlign: TextAlign.center,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: ClTokens.space5),
                SizedBox(
                  height: ClTokens.buttonHeight,
                  child: FilledButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    child: const Text('Listo'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

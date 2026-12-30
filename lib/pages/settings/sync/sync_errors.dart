import '../../../l10n/app_localizations.dart';
import '../../../services/sync/sync_api_client.dart';

String syncServerErrorText(AppLocalizations l10n, Object error) {
  if (error is! SyncApiException) return l10n.errorOccurred('$error');
  if (error.isNetwork || error.status == 503) return l10n.syncErrorUnreachable;
  if (error.isNotSossoldi) return l10n.syncErrorNotSossoldi;
  if (error.isUnsupportedVersion) return l10n.syncErrorVersion;
  if (error.isInsecureAddress) return l10n.syncErrorInsecureAddress;
  if (error.isHttpsRequired) return l10n.syncErrorHttpsRequired;
  if (error.isInvalidAddress) return l10n.syncErrorInvalidAddress;
  return l10n.errorOccurred(error.detail ?? error.title);
}

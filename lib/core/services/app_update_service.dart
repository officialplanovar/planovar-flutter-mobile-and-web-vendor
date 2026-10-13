import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:in_app_update/in_app_update.dart';

/// Google Play in-app update checker — configured for IMMEDIATE updates.
///
/// On Android, asks Play whether a newer version is available on the track the
/// app was installed from (production or a testing track) and, when so, runs a
/// full-screen **immediate** (blocking) update — the user must update before
/// continuing. It also resumes an immediate update that was interrupted (e.g.
/// the user backgrounded the app mid-flow). Flexible (background) updates are
/// only a fallback for the rare case Play won't allow an immediate one.
///
/// No-op on iOS/web, and safely ignored when the app wasn't installed from Play
/// (e.g. a locally sideloaded debug build), so it never disrupts normal use.
class AppUpdateService {
  static bool _checked = false;

  /// Checks once per app launch. Fire-and-forget from a screen's initState.
  static Future<void> checkForUpdate() async {
    if (_checked) return;
    _checked = true;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final info = await InAppUpdate.checkForUpdate();

      // Resume an immediate update that was started but not finished.
      if (info.updateAvailability ==
          UpdateAvailability.developerTriggeredUpdateInProgress) {
        await InAppUpdate.performImmediateUpdate();
        return;
      }

      if (info.updateAvailability != UpdateAvailability.updateAvailable) return;

      // Force a full-screen, blocking (IMMEDIATE) update.
      if (info.immediateUpdateAllowed) {
        await InAppUpdate.performImmediateUpdate();
      } else if (info.flexibleUpdateAllowed) {
        // Fallback only if Play won't allow an immediate update right now.
        await InAppUpdate.startFlexibleUpdate();
        await InAppUpdate.completeFlexibleUpdate();
      }
    } catch (_) {
      // Not installed from Play / no Play services / user dismissed — ignore.
    }
  }
}

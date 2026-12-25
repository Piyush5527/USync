import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:http/http.dart' as http;

import '../domain/calendar_api.dart';
import 'google_calendar_api.dart';

/// Calendar consent, asked for separately from signing in. Android keeps the
/// grant and hands out short-lived tokens; the app stores none.
class GoogleCalendarAuth implements CalendarAuth {
  GoogleCalendarAuth([http.Client? client]) : _client = client ?? http.Client();

  static const scopes = [
    'https://www.googleapis.com/auth/calendar.events',
    'https://www.googleapis.com/auth/calendar.calendarlist.readonly',
  ];

  final http.Client _client;

  GoogleSignInPlatform get _google => GoogleSignInPlatform.instance;

  @override
  Future<CalendarApi> open({
    String? accountEmail,
    required bool interactive,
  }) async {
    var token = await _token(accountEmail, interactive: interactive);
    return GoogleCalendarApi(_client, ({bool fresh = false}) async {
      if (fresh) {
        await _google.clearAuthorizationToken(
            ClearAuthorizationTokenParams(accessToken: token));
        token = await _token(accountEmail, interactive: false);
      }
      return token;
    });
  }

  @override
  Future<void> disconnect(String accountEmail) async {
    // The plugin only revokes accounts it has used since the app started.
    await _token(accountEmail, interactive: false);
    await _google.disconnect(const DisconnectParams());
  }

  Future<String> _token(String? email, {required bool interactive}) async {
    try {
      final data = await _google.clientAuthorizationTokensForScopes(
        ClientAuthorizationTokensForScopesParameters(
          request: AuthorizationRequestDetails(
            scopes: scopes,
            userId: null,
            email: email,
            promptIfUnauthorized: interactive,
          ),
        ),
      );
      if (data != null) return data.accessToken;
      throw const CalendarAuthFailure();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const CalendarAuthFailure('Calendar access was not given.');
      }
      throw const CalendarAuthFailure();
    }
  }
}

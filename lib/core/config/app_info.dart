/// Public details. Fill these in before release, and the same in `hosting/`.
abstract final class AppInfo {
  static const developerName = '';
  static const contactEmail = '';

  static const _web = 'https://usync-bf679.web.app';
  static final privacyUrl = Uri.parse('$_web/privacy');
  static final termsUrl = Uri.parse('$_web/terms');
}

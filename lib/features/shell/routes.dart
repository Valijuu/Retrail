/// App route paths, mirroring the original `NavigationItem` set.
/// How long a route fades in or out.
const routeFadeDuration = Duration(milliseconds: 180);

abstract final class AppRoutes {
  static const splash = '/splash';
  static const init = '/init';
  static const profilePicture = '/init/photo';
  static const activityPicker = '/init/photo/activity';
  static const main = '/';
  static const timer = '/timer';
  static const ride = '/ride';
  static const follow = '/follow';
  static const stats = '/stats';
}

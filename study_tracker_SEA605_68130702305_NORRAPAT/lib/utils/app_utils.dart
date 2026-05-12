class AppUtils {
  static String formatError(Object e) =>
      e.toString().replaceFirst('Exception: ', '');
}

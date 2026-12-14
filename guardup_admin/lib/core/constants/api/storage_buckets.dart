final class StorageBuckets {
  const StorageBuckets._();

  static const String admin = "admin";
  static const String user = "user";

  /// Private; open files with a signed link.
  static const String chat = "chat";

  /// Ad banners; a user writes only inside its own `<auth.uid()>/` folder.
  static const String promotions = "promotions";
}

final class StorageFolders {
  const StorageFolders._();

  static const String services = "services";
  static const String materialType = "material-type";
  static const String vehicleType = "vehicle-type";
}

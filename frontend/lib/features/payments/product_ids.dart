/// The in-app purchase product ID for a service package. The same ID is
/// created in App Store Connect and in Google Play Console, e.g.
/// `branding_identity_business`. Lowercase letters, digits and underscores
/// only, which both stores accept.
String productIdFor(String serviceId, String packageId) =>
    '${serviceId}_$packageId'.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]+'),
      '_',
    );

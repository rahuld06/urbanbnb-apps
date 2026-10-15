// Configures the android/ and ios/ folders that `flutter create` generates,
// so you never have to hand-edit Gradle or Info.plist files.
//
// Run from the repository root (the folder that contains apps/ and tool/):
//   dart run tool/setup.dart guest
//   dart run tool/setup.dart host
//
// It is safe to run more than once.
import 'dart:io';

class AppSpec {
  const AppSpec(this.folder, this.applicationId, this.label, {this.camera = false});
  final String folder;
  final String applicationId;
  final String label;
  final bool camera;
}

const apps = {
  'guest': AppSpec('apps/guest', 'in.urbanbnb.guest', 'UrbanBnB'),
  'host': AppSpec('apps/host', 'in.urbanbnb.host', 'UrbanBnB Host', camera: true),
};

void main(List<String> args) {
  if (args.isEmpty || !apps.containsKey(args.first)) {
    stderr.writeln('Usage: dart run tool/setup.dart guest|host');
    exit(64);
  }
  final app = apps[args.first]!;
  final root = Directory(app.folder);
  if (!root.existsSync()) _fail('Cannot find ${app.folder}. Run this from the repository root.');
  if (!Directory('${app.folder}/android').existsSync() || !Directory('${app.folder}/ios').existsSync()) {
    _fail('No android/ or ios/ folder yet. First run, inside ${app.folder}:\n'
        '  flutter create --org in.urbanbnb --platforms=android,ios .');
  }

  _android(app);
  _ios(app);
  stdout.writeln('\nDone. ${app.label} is configured as ${app.applicationId}.');
}

void _android(AppSpec app) {
  final dir = '${app.folder}/android/app';
  final gradle = [File('$dir/build.gradle.kts'), File('$dir/build.gradle')].firstWhere(
    (f) => f.existsSync(),
    orElse: () => _fail('android/app/build.gradle(.kts) not found'),
  );
  var g = gradle.readAsStringSync();
  final kts = gradle.path.endsWith('.kts');

  // Application id shown on the Play Store.
  g = g.replaceAllMapped(RegExp(r'applicationId\s*=?\s*"[^"]*"'),
      (_) => kts ? 'applicationId = "${app.applicationId}"' : 'applicationId "${app.applicationId}"');
  // Firebase Auth and the payment SDK need Android 6.0+.
  g = g.replaceAllMapped(RegExp(r'minSdk(Version)?\s*=?\s*(flutter\.minSdkVersion|\d+)'),
      (m) => kts ? 'minSdk = 23' : 'minSdkVersion 23');
  gradle.writeAsStringSync(g);
  stdout.writeln('✓ ${gradle.path}: applicationId ${app.applicationId}, minSdk 23');

  final manifestFile = File('$dir/src/main/AndroidManifest.xml');
  var m = manifestFile.readAsStringSync();
  m = m.replaceAllMapped(RegExp(r'android:label="[^"]*"'), (_) => 'android:label="${app.label}"');

  final permissions = [
    'android.permission.INTERNET',
    if (app.camera) 'android.permission.CAMERA',
  ];
  for (final p in permissions) {
    if (!m.contains('"$p"')) {
      m = m.replaceFirst(RegExp(r'<application'), '<uses-permission android:name="$p"/>\n    <application');
    }
  }

  // Android 11+ only lets apps open links, dial and email if they declare it.
  if (!m.contains('android.intent.action.DIAL')) {
    const queries = '''
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
        <intent>
            <action android:name="android.intent.action.DIAL" />
            <data android:scheme="tel" />
        </intent>
        <intent>
            <action android:name="android.intent.action.SENDTO" />
            <data android:scheme="mailto" />
        </intent>
''';
    if (m.contains('<queries>')) {
      m = m.replaceFirst('<queries>', '<queries>\n$queries');
    } else {
      m = m.replaceFirst('</manifest>', '    <queries>\n$queries    </queries>\n</manifest>');
    }
  }
  manifestFile.writeAsStringSync(m);
  stdout.writeln('✓ AndroidManifest.xml: label, permissions, link handling');

  // Keep rules for release builds (code shrinking would otherwise break Razorpay).
  final proguard = File('$dir/proguard-rules.pro');
  const rules = '''
# Razorpay
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** {*;}
-optimizations !method/inlining/
-keepclasseswithmembers class * {
  public void onPayment*(...);
}
''';
  if (!proguard.existsSync() || !proguard.readAsStringSync().contains('com.razorpay')) {
    proguard.writeAsStringSync((proguard.existsSync() ? proguard.readAsStringSync() : '') + rules);
    stdout.writeln('✓ proguard-rules.pro: Razorpay keep rules');
  }
}

void _ios(AppSpec app) {
  final plistFile = File('${app.folder}/ios/Runner/Info.plist');
  if (!plistFile.existsSync()) _fail('ios/Runner/Info.plist not found');
  var p = plistFile.readAsStringSync();

  String setKey(String plist, String key, String value) {
    final re = RegExp('<key>$key</key>\\s*<string>[^<]*</string>');
    final entry = '<key>$key</key>\n\t<string>$value</string>';
    return re.hasMatch(plist) ? plist.replaceFirst(re, entry) : plist.replaceFirst('<dict>', '<dict>\n\t$entry');
  }

  p = setKey(p, 'CFBundleDisplayName', app.label);
  p = setKey(p, 'NSPhotoLibraryUsageDescription',
      app.camera ? 'Choose photos of your place and your ID documents.' : 'Attach photos to a support request or a problem report.');
  p = setKey(p, 'NSCameraUsageDescription',
      app.camera ? 'Scan guests\' check-in codes and photograph your documents.' : 'Take photos for a problem report.');
  plistFile.writeAsStringSync(p);
  stdout.writeln('✓ Info.plist: app name and permission messages');

  // Firebase needs iOS 13 or later.
  final pbx = File('${app.folder}/ios/Runner.xcodeproj/project.pbxproj');
  if (pbx.existsSync()) {
    pbx.writeAsStringSync(pbx
        .readAsStringSync()
        .replaceAll(RegExp(r'IPHONEOS_DEPLOYMENT_TARGET = \d+(\.\d+)?;'), 'IPHONEOS_DEPLOYMENT_TARGET = 13.0;')
        // Same bundle id as the Android application id; the test target keeps its suffix.
        .replaceAllMapped(RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = [^;]*?(\.RunnerTests)?;'),
            (m) => 'PRODUCT_BUNDLE_IDENTIFIER = ${app.applicationId}${m[1] ?? ''};'));
  }
  final podfile = File('${app.folder}/ios/Podfile');
  if (podfile.existsSync()) {
    podfile.writeAsStringSync(podfile.readAsStringSync()
        .replaceAll(RegExp(r"^#?\s*platform :ios, '[\d.]+'", multiLine: true), "platform :ios, '13.0'"));
  }
  stdout.writeln('✓ iOS deployment target 13.0');
  stdout.writeln('✓ iOS bundle identifier ${app.applicationId}');
  stdout.writeln('  Before running on an iPhone: open ios/Runner.xcworkspace in Xcode → Runner → Signing & Capabilities\n'
      '  and pick your Apple team (needs an Apple Developer account).');
}

Never _fail(String message) {
  stderr.writeln('✗ $message');
  exit(1);
}

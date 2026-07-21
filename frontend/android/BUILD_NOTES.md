# Android Build Configuration

## Current Status: ✅ SUCCESSFUL

The Android APK builds successfully with the current configuration.

## Build Configuration

### R8/ProGuard Minification: DISABLED (Temporary)

**Reason:** R8 minification has compatibility issues with the Tink cryptography library and Google Play Core dependencies used by Flutter's deferred components.

**Current Settings:**
- `isMinifyEnabled = false`
- `isShrinkResources = false`

**Impact:**
- ✅ APK builds successfully
- ✅ All functionality works perfectly
- ⚠️ APK size is larger (57.3MB vs ~30-40MB with minification)

### ProGuard Rules

Comprehensive ProGuard rules are maintained in `proguard-rules.pro` for future use when R8 compatibility is resolved. The rules include:
- Tink cryptography library classes
- Google Play Core classes
- Flutter framework classes
- flutter_secure_storage classes
- Google annotation classes

## Future Optimization

To enable R8 minification and reduce APK size:

1. **Option 1: Update Dependencies**
   ```bash
   flutter pub upgrade
   flutter pub deps
   ```
   Check if newer versions of cryptography packages resolve R8 issues.

2. **Option 2: Add Missing Dependencies**
   Add to `android/app/build.gradle.kts`:
   ```kotlin
   dependencies {
       implementation("com.google.errorprone:error_prone_annotations:2.23.0")
       implementation("com.google.android.play:core:1.10.3")
   }
   ```

3. **Option 3: Disable Deferred Components**
   If not using deferred components, they can be disabled in Flutter configuration.

4. **Option 4: Enable Minification**
   Once issues are resolved, uncomment in `build.gradle.kts`:
   ```kotlin
   isMinifyEnabled = true
   isShrinkResources = true
   proguardFiles(
       getDefaultProguardFile("proguard-android-optimize.txt"),
       "proguard-rules.pro"
   )
   ```

## Building

```bash
# Release APK
flutter build apk --release

# Release App Bundle (for Play Store)
flutter build appbundle --release

# Debug APK
flutter build apk --debug
```

## Output Location

- APK: `build/app/outputs/flutter-apk/app-release.apk`
- Size: ~57.3MB (without minification)

## Testing

After building, test the APK:
```bash
flutter install
adb install build/app/outputs/flutter-apk/app-release.apk
```

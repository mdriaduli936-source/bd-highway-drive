#!/usr/bin/env bash
# Builds the Android app and publishes it to Releases.
set -euo pipefail
M=app/src/main
mkdir -p $M/assets $M/java/com/mahinframe/highway $M/res/drawable
cp index.html $M/assets/
cat > settings.gradle <<'EOF'
pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
include ':app'
EOF
cat > app/build.gradle <<EOF
plugins { id 'com.android.application' version '8.5.2' }
android {
  namespace 'com.mahinframe.highway'
  compileSdk 34
  defaultConfig { applicationId 'com.mahinframe.highway'; minSdk 24; targetSdk 34; versionCode ${GITHUB_RUN_NUMBER:-2}; versionName '2.0' }
}
EOF
cat > $M/AndroidManifest.xml <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <uses-permission android:name="android.permission.INTERNET"/>
  <uses-permission android:name="android.permission.VIBRATE"/>
  <application android:label="বাংলাদেশ হাইওয়ে ড্রাইভ" android:icon="@drawable/icon"
      android:theme="@android:style/Theme.Black.NoTitleBar.Fullscreen">
    <activity android:name=".MainActivity" android:exported="true"
        android:screenOrientation="fullSensor" android:configChanges="orientation|screenSize|screenLayout|smallestScreenSize|keyboardHidden">
      <intent-filter>
        <action android:name="android.intent.action.MAIN"/>
        <category android:name="android.intent.category.LAUNCHER"/>
      </intent-filter>
    </activity>
  </application>
</manifest>
EOF
cat > $M/res/drawable/icon.xml <<'EOF'
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
  <path android:fillColor="#006A4E" android:pathData="M0,0h108v108h-108z"/>
  <path android:fillColor="#505358" android:pathData="M45,10h18l27,98h-72z"/>
  <path android:fillColor="#F42A41" android:pathData="M37,56h34l8,18v16h-50v-16z"/>
  <path android:fillColor="#16232E" android:pathData="M40,60h28l5,12h-38z"/>
</vector>
EOF
cat > $M/java/com/mahinframe/highway/MainActivity.java <<'EOF'
package com.mahinframe.highway;
import android.app.Activity;
import android.content.Intent;
import android.view.View;
import android.webkit.WebResourceRequest;
import android.webkit.WebViewClient;
import android.os.Bundle;
import android.view.WindowManager;
import android.webkit.WebView;
public class MainActivity extends Activity {
  private WebView web;
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
    web = new WebView(this);
    web.getSettings().setJavaScriptEnabled(true);
    web.getSettings().setDomStorageEnabled(true);
    web.getSettings().setMediaPlaybackRequiresUserGesture(false);
    web.getSettings().setUserAgentString("BDHighwayDrive/2.0 (+https://github.com/mdriaduli936-source/bd-highway-drive)");
    web.setWebViewClient(new WebViewClient() {
      @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
        startActivity(new Intent(Intent.ACTION_VIEW, r.getUrl()));
        return true;
      }
    });
    setContentView(web);
    web.loadUrl("file:///android_asset/index.html");
  }
  @Override public void onWindowFocusChanged(boolean f) {
    super.onWindowFocusChanged(f);
    if (f) getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
        | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_LAYOUT_STABLE);
  }
  @Override protected void onPause() { super.onPause(); web.onPause(); }
  @Override protected void onResume() { super.onResume(); web.onResume(); }
  @Override public void onBackPressed() {
    web.evaluateJavascript("(function(){if(S){document.getElementById('back').click();return 1}return 0})()",
        r -> { if (!"1".equals(r)) finish(); });
  }
}
EOF

gradle assembleDebug --no-daemon
cp app/build/outputs/apk/debug/app-debug.apk BD-Highway-Drive.apk
gh release create "v${GITHUB_RUN_NUMBER}" BD-Highway-Drive.apk --title "APK ${GITHUB_RUN_NUMBER}" --notes "Android app"

# Create config.json (map server addresses) in the repo if it is not there yet.
if [ ! -f config.json ]; then
  echo '{"map":true,"tiles":"https://tile.openstreetmap.org/{z}/{x}/{y}.png","router":"https://router.project-osrm.org/route/v1/driving/"}' > config.json
  { git add config.json &&
    git -c user.name=github-actions -c user.email=github-actions@users.noreply.github.com commit -m "Add config.json" &&
    git push; } || echo "config.json was not saved; the app uses its built-in settings"
fi

set -e
[ -d app ] && cp -r app /tmp/app-backup
mkdir -p app/src/main/java/com/verxion/premium .github/workflows

cat > settings.gradle.kts <<'EOF'
pluginManagement {
    repositories { google(); mavenCentral(); gradlePluginPortal() }
}
dependencyResolutionManagement {
    repositories { google(); mavenCentral() }
}
rootProject.name = "verxion-premium"
include(":app")
EOF

cat > build.gradle.kts <<'EOF'
plugins {
    id("com.android.application") version "9.4.0" apply false
}
EOF

cat > app/build.gradle.kts <<'EOF'
plugins {
    id("com.android.application")
}
android {
    namespace = "com.verxion.premium"
    compileSdk = 36
    defaultConfig {
        applicationId = "com.verxion.premium"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "0.1"
    }
}
EOF

cat > app/src/main/AndroidManifest.xml <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application android:label="VERXION"
        android:theme="@android:style/Theme.Material.NoActionBar">
        <activity android:name=".MainActivity" android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity>
    </application>
</manifest>
EOF

cat > app/src/main/java/com/verxion/premium/MainActivity.kt <<'EOF'
package com.verxion.premium

import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.widget.TextView

class MainActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(TextView(this).apply {
            text = "VERXION Premium"
            textSize = 28f
            gravity = Gravity.CENTER
            setTextColor(Color.rgb(0, 150, 255))
            setBackgroundColor(Color.BLACK)
        })
    }
}
EOF

cat > .github/workflows/apk.yml <<'EOF'
name: Build APK
on: [push, workflow_dispatch]
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: 17
      - uses: gradle/actions/setup-gradle@v4
        with:
          gradle-version: 9.6.0
      - run: gradle assembleDebug
      - uses: actions/upload-artifact@v4
        with:
          name: verxion-apk
          path: app/build/outputs/apk/debug/*.apk
EOF

git add settings.gradle.kts build.gradle.kts app .github
git commit -m "APK pertama"
git push
echo "SELESAI"

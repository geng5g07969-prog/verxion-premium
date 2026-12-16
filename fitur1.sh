set -e
sed -i 's/minSdk = 26/minSdk = 29/; s/versionCode = 1$/versionCode = 2/; s/versionName = "0.1"/versionName = "0.2"/' app/build.gradle.kts
sed -i 's|<application android:label|<uses-permission android:name="android.permission.INTERNET"/>\n    <application android:label|' app/src/main/AndroidManifest.xml

cat > app/src/main/java/com/verxion/premium/MainActivity.kt <<'EOF'
package com.verxion.premium

import android.app.Activity
import android.app.DownloadManager
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.os.Environment
import android.view.Gravity
import android.webkit.URLUtil
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast

class MainActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val title = TextView(this).apply {
            text = "VERXION Premium"
            textSize = 28f
            gravity = Gravity.CENTER
            setTextColor(Color.rgb(0, 150, 255))
        }
        val input = EditText(this).apply {
            hint = "Tempel link file (https://...)"
            isSingleLine = true
            setTextColor(Color.WHITE)
            setHintTextColor(Color.GRAY)
        }
        val button = Button(this).apply { text = "Unduh" }
        button.setOnClickListener { download(input.text.toString().trim()) }

        setContentView(LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(48, 48, 48, 48)
            setBackgroundColor(Color.BLACK)
            addView(title)
            addView(input)
            addView(button)
        })
    }

    private fun download(url: String) {
        if (!url.startsWith("https://")) {
            toast("Link harus diawali https://")
            return
        }
        try {
            val name = URLUtil.guessFileName(url, null, null)
            val request = DownloadManager.Request(Uri.parse(url))
                .setTitle(name)
                .setNotificationVisibility(
                    DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                .setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, name)
            getSystemService(DownloadManager::class.java).enqueue(request)
            toast("Mulai mengunduh: $name")
        } catch (e: Exception) {
            toast("Gagal: ${e.message}")
        }
    }

    private fun toast(message: String) {
        Toast.makeText(this, message, Toast.LENGTH_LONG).show()
    }
}
EOF

git add app
git commit -m "Fitur unduh link"
git push
echo "SELESAI"

set -e
sed -i 's/versionCode = 3$/versionCode = 4/; s/versionName = "0.3"/versionName = "0.4"/' app/build.gradle.kts

cat > app/src/main/java/com/verxion/premium/MainActivity.kt <<'EOF'
package com.verxion.premium

import android.app.Activity
import android.app.DownloadManager
import android.content.ClipboardManager
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.webkit.URLUtil
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import java.net.HttpURLConnection
import java.net.URL

class MainActivity : Activity() {
    private lateinit var status: TextView
    private lateinit var input: EditText
    private val handler = Handler(Looper.getMainLooper())
    private var downloadId = -1L
    private var fileName = ""
    private var attempt = 0

    private val checker = object : Runnable {
        override fun run() {
            if (showStatus()) handler.postDelayed(this, 1000)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val title = TextView(this).apply {
            text = "VERXION Premium"
            textSize = 28f
            gravity = Gravity.CENTER
            setTextColor(Color.rgb(0, 150, 255))
        }
        input = EditText(this).apply {
            hint = "Tempel link file (https://...)"
            isSingleLine = true
            setTextColor(Color.WHITE)
            setHintTextColor(Color.GRAY)
        }
        status = TextView(this).apply {
            text = "Versi 0.4 - siap"
            textSize = 18f
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
        }

        setContentView(LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(48, 48, 48, 48)
            setBackgroundColor(Color.BLACK)
            addView(title)
            addView(input)
            addView(button("Tempel") { paste() })
            addView(button("Hapus") { input.setText("") })
            addView(button("Unduh") { check(input.text.toString().trim()) })
            addView(button("Lihat unduhan") { openList() })
            addView(status)
        })
    }

    private fun button(label: String, action: () -> Unit) = Button(this).apply {
        text = label
        setOnClickListener { action() }
    }

    private fun paste() {
        val clip = getSystemService(ClipboardManager::class.java).primaryClip
        val value = if (clip != null && clip.itemCount > 0) clip.getItemAt(0).text else null
        if (value == null) status.text = "Belum ada link yang disalin"
        else input.setText(value.toString().trim())
    }

    private fun openList() {
        try {
            startActivity(Intent(DownloadManager.ACTION_VIEW_DOWNLOADS))
        } catch (e: Exception) {
            status.text = "Daftar unduhan tidak bisa dibuka"
        }
    }

    // Tanya server dulu isinya apa, baru unduh
    private fun check(url: String) {
        handler.removeCallbacks(checker)
        val current = ++attempt
        if (!url.startsWith("https://")) {
            status.text = "Link harus diawali https://"
            return
        }
        status.text = "Memeriksa link..."
        Thread {
            try {
                val connection = URL(url).openConnection() as HttpURLConnection
                connection.connectTimeout = 15000
                connection.readTimeout = 15000
                val code = connection.responseCode
                val type = connection.contentType
                val disposition = connection.getHeaderField("Content-Disposition")
                val finalUrl = connection.url.toString()
                connection.disconnect()
                runOnUiThread {
                    if (current != attempt) return@runOnUiThread
                    if (code >= 400) {
                        status.text = "Link ditolak server, kode $code"
                    } else if (type?.startsWith("text/html") == true) {
                        status.text = "Ini halaman web, bukan file"
                    } else {
                        download(url, URLUtil.guessFileName(finalUrl, disposition, type))
                    }
                }
            } catch (e: Exception) {
                runOnUiThread {
                    if (current == attempt) status.text = "Link tidak bisa diperiksa"
                }
            }
        }.start()
    }

    private fun download(url: String, name: String) {
        try {
            fileName = name
            val request = DownloadManager.Request(Uri.parse(url))
                .setTitle(name)
                .setNotificationVisibility(
                    DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                .setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, name)
            downloadId = getSystemService(DownloadManager::class.java).enqueue(request)
            status.text = "Memulai: $name"
            handler.post(checker)
        } catch (e: Exception) {
            status.text = "Gagal: ${e.message}"
        }
    }

    // true = masih perlu dicek lagi
    private fun showStatus(): Boolean {
        val query = DownloadManager.Query().setFilterById(downloadId)
        getSystemService(DownloadManager::class.java).query(query).use { c ->
            if (!c.moveToFirst()) {
                status.text = "Unduhan hilang atau dibatalkan"
                return false
            }
            val state = c.getInt(c.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS))
            val reason = c.getInt(c.getColumnIndexOrThrow(DownloadManager.COLUMN_REASON))
            status.text = when (state) {
                DownloadManager.STATUS_PENDING -> "Menunggu: $fileName"
                DownloadManager.STATUS_RUNNING -> "Mengunduh: $fileName"
                DownloadManager.STATUS_PAUSED -> "Tertahan, kode $reason"
                DownloadManager.STATUS_SUCCESSFUL -> "BERHASIL: $fileName"
                else -> "GAGAL, kode $reason"
            }
            return state != DownloadManager.STATUS_SUCCESSFUL &&
                state != DownloadManager.STATUS_FAILED
        }
    }

    override fun onDestroy() {
        handler.removeCallbacks(checker)
        super.onDestroy()
    }
}
EOF

git add app
git commit -m "Tempel, Hapus, tolak halaman web"
git push
echo "SELESAI"

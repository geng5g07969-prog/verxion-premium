set -e
sed -i 's/versionCode = 2$/versionCode = 3/; s/versionName = "0.2"/versionName = "0.3"/' app/build.gradle.kts

cat > app/src/main/java/com/verxion/premium/MainActivity.kt <<'EOF'
package com.verxion.premium

import android.app.Activity
import android.app.DownloadManager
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

class MainActivity : Activity() {
    private lateinit var status: TextView
    private val handler = Handler(Looper.getMainLooper())
    private var downloadId = -1L
    private var fileName = ""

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
        val input = EditText(this).apply {
            hint = "Tempel link file (https://...)"
            isSingleLine = true
            setTextColor(Color.WHITE)
            setHintTextColor(Color.GRAY)
        }
        val button = Button(this).apply { text = "Unduh" }
        button.setOnClickListener { download(input.text.toString().trim()) }
        val list = Button(this).apply { text = "Lihat unduhan" }
        list.setOnClickListener {
            try {
                startActivity(Intent(DownloadManager.ACTION_VIEW_DOWNLOADS))
            } catch (e: Exception) {
                status.text = "Daftar unduhan tidak bisa dibuka"
            }
        }
        status = TextView(this).apply {
            text = "Versi 0.3 - siap"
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
            addView(button)
            addView(list)
            addView(status)
        })
    }

    private fun download(url: String) {
        handler.removeCallbacks(checker)
        if (!url.startsWith("https://")) {
            status.text = "Link harus diawali https://"
            return
        }
        try {
            fileName = URLUtil.guessFileName(url, null, null)
            val request = DownloadManager.Request(Uri.parse(url))
                .setTitle(fileName)
                .setNotificationVisibility(
                    DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                .setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, fileName)
            downloadId = getSystemService(DownloadManager::class.java).enqueue(request)
            status.text = "Memulai: $fileName"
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
git commit -m "Status unduhan"
git push
echo "SELESAI"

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

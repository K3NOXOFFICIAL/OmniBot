package cn.com.omnimind.baselib.vscreen

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.provider.AlarmClock
import android.view.WindowManager
import android.widget.Button

/** Shown as a dialog, so the app below stays visible. Its button opens the clock, a singleTask app. */
class DialogPageActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(Button(this).apply {
            text = "Dialog page"
            setOnClickListener { startActivity(Intent(AlarmClock.ACTION_SHOW_ALARMS)) }
        })
    }
}

/** An open page whose button leads to a FLAG_SECURE page; BACK returns. */
class ProtectedPageActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val secure = intent.getBooleanExtra(SECURE, false)
        if (secure) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        setContentView(Button(this).apply {
            text = if (secure) "Secret 4711" else "Show protected page"
            if (!secure) setOnClickListener {
                startActivity(Intent(this@ProtectedPageActivity, ProtectedPageActivity::class.java).putExtra(SECURE, true))
            }
        })
    }

    private companion object {
        const val SECURE = "secure"
    }
}

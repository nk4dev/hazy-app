package me.nknighta.apps.hazy

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun getInitialRoute(): String? {
        if (intent?.data?.scheme == "hazymobile") {
            return "/splash"
        }
        return super.getInitialRoute()
    }

    override fun onNewIntent(intent: Intent) {
        if (intent.data?.scheme == "hazymobile") {
            // Foreground-return signal from Connect with Hazy loopback OAuth;
            // consume it without forwarding a deep-link route push to GoRouter.
            setIntent(intent)
            return
        }
        super.onNewIntent(intent)
    }
}

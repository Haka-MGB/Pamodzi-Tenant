package com.example.pamodzi_tenant

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import androidx.lifecycle.lifecycleScope
import com.clerk.api.Clerk
import com.clerk.api.network.serialization.ClerkResult
import kotlinx.coroutines.launch

class MainActivity : FlutterActivity() {
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "signIn" -> signIn(result)
                "getSessionToken" -> getSessionToken(result)
                "signOut" -> signOut(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun signIn(result: MethodChannel.Result) {
        pendingResult = result
        startActivityForResult(Intent(this, ClerkAuthActivity::class.java), AUTH_REQUEST)
    }

    private fun getSessionToken(result: MethodChannel.Result) {
        lifecycleScope.launch {
            when (val token = Clerk.auth.getToken()) {
                is ClerkResult.Success -> result.success(token.value)
                is ClerkResult.Failure -> result.success(null)
            }
        }
    }

    private fun signOut(result: MethodChannel.Result) {
        lifecycleScope.launch {
            Clerk.auth.signOut()
            result.success(null)
        }
    }

    @Deprecated("Used for compatibility with FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != AUTH_REQUEST) return
        val result = pendingResult
        pendingResult = null
        if (resultCode == Activity.RESULT_OK) {
            result?.success(data?.getStringExtra(ClerkAuthActivity.EXTRA_TOKEN))
        } else {
            result?.error("clerk_cancelled", "Clerk sign-in was cancelled.", null)
        }
    }

    companion object {
        private const val CHANNEL = "pamodzi/clerk_auth"
        private const val AUTH_REQUEST = 7001
    }
}

package com.example.pamodzi_tenant

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.lifecycleScope
import com.clerk.api.Clerk
import com.clerk.api.network.serialization.ClerkResult
import com.clerk.ui.auth.AuthView
import kotlinx.coroutines.launch

class ClerkAuthActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            val initialized by Clerk.isInitialized.collectAsStateWithLifecycle()
            val authComplete by Clerk.isAuthFlowCompleteFlow.collectAsStateWithLifecycle()

            LaunchedEffect(authComplete) {
                if (!authComplete) return@LaunchedEffect
                lifecycleScope.launch {
                    when (val result = Clerk.auth.getToken()) {
                        is ClerkResult.Success -> finishWithToken(result.value)
                        is ClerkResult.Failure -> finishCancelled()
                    }
                }
            }

            if (initialized) {
                if (authComplete) {
                    Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator()
                    }
                } else {
                    AuthView(isDismissible = false)
                }
            } else {
                Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator()
                }
            }
        }
    }

    private fun finishWithToken(token: String) {
        setResult(Activity.RESULT_OK, Intent().putExtra(EXTRA_TOKEN, token))
        finish()
    }

    private fun finishCancelled() {
        setResult(Activity.RESULT_CANCELED)
        finish()
    }

    companion object {
        const val EXTRA_TOKEN = "clerk_session_token"
    }
}

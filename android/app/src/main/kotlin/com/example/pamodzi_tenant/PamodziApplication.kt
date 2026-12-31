package com.example.pamodzi_tenant

import com.clerk.api.Clerk
import io.flutter.app.FlutterApplication

class PamodziApplication : FlutterApplication() {
    override fun onCreate() {
        super.onCreate()
        Clerk.initialize(this, BuildConfig.CLERK_PUBLISHABLE_KEY)
    }
}

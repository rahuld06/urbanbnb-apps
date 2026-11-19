package `in`.urbanbnb.urbanbnb_guest

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The server sends alerts on this channel (FCM_ANDROID_CHANNEL); Android 8+
        // only shows them with sound and heads-up once the channel exists.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "urbanbnb_default",
                "Bookings and messages",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply { description = "Booking requests, confirmations, payouts and messages" }
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
        }
    }
}

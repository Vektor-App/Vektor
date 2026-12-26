package app.vektor.poster;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.res.Resources;
import android.util.Base64;
import java.nio.charset.StandardCharsets;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * Shows a notification as a bank does. The extra {@code notification} is JSON in
 * Base64: {@code id}, {@code title}, {@code text}, {@code group},
 * {@code isSummary}, {@code when}; {@code isHidden} puts the words of Android for a text with a
 * one-time code instead of the text. The answer is the id and the time of it.
 */
public class PostReceiver extends BroadcastReceiver {
    private static final String CHANNEL = "bank";

    @Override
    public void onReceive(Context context, Intent intent) {
        try {
            byte[] json = Base64.decode(intent.getStringExtra("notification"), Base64.DEFAULT);
            JSONObject notification = new JSONObject(new String(json, StandardCharsets.UTF_8));
            setResult(1, notification.getInt("id") + " " + show(context, notification), null);
        } catch (JSONException error) {
            setResult(2, error.getMessage(), null);
        }
    }

    private static long show(Context context, JSONObject notification) throws JSONException {
        NotificationManager manager = context.getSystemService(NotificationManager.class);
        manager.createNotificationChannel(
                new NotificationChannel(CHANNEL, "Bank", NotificationManager.IMPORTANCE_DEFAULT));

        long now = System.currentTimeMillis();
        manager.notify(
                notification.getInt("id"),
                new Notification.Builder(context, CHANNEL)
                        .setSmallIcon(android.R.drawable.ic_dialog_info)
                        .setContentTitle(notification.getString("title"))
                        .setContentText(
                                notification.optBoolean("isHidden")
                                        ? hiddenText()
                                        : notification.getString("text"))
                        .setGroup(notification.optString("group", null))
                        .setGroupSummary(notification.optBoolean("isSummary"))
                        .setWhen(notification.optLong("when", now))
                        .build());

        return now;
    }

    private static String hiddenText() {
        Resources system = Resources.getSystem();

        return system.getString(
                system.getIdentifier("redacted_notification_message", "string", "android"));
    }
}

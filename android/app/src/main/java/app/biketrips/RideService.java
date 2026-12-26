package app.biketrips;

import android.Manifest;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ServiceInfo;
import android.location.Location;
import android.location.LocationListener;
import android.location.LocationManager;
import android.os.Build;
import android.os.Bundle;
import android.os.IBinder;
import android.os.Looper;
import android.os.PowerManager;
import android.util.Log;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.Locale;

/** Records GPS points to a file while a ride is running, including when the screen is locked. */
public class RideService extends Service implements LocationListener {
    private static final String TAG = "BikeTrips";
    private static final String CHANNEL = "ride";
    private static final Object LOCK = new Object();
    private LocationManager locations;
    private PowerManager.WakeLock wake;

    private static File queue(Context c) { return new File(c.getFilesDir(), "points.txt"); }

    static void clear(Context c) {
        synchronized (LOCK) { queue(c).delete(); }
    }

    /** Returns the points recorded since the last call as a JSON array, and empties the file. */
    static String drain(Context c) {
        synchronized (LOCK) {
            File f = queue(c);
            if (!f.exists()) return "[]";
            try {
                String s = new String(Files.readAllBytes(f.toPath()), StandardCharsets.UTF_8);
                f.delete();
                int end = s.lastIndexOf('\n');
                return end < 0 ? "[]" : "[" + s.substring(0, end).replace('\n', ',') + "]";
            } catch (IOException e) {
                Log.w(TAG, "Could not read points", e);
                return "[]";
            }
        }
    }

    @Override public int onStartCommand(Intent intent, int flags, int startId) {
        NotificationManager nm = getSystemService(NotificationManager.class);
        nm.createNotificationChannel(new NotificationChannel(CHANNEL, "Ride recording", NotificationManager.IMPORTANCE_LOW));
        PendingIntent open = PendingIntent.getActivity(this, 0, new Intent(this, MainActivity.class), PendingIntent.FLAG_IMMUTABLE);
        Notification n = new Notification.Builder(this, CHANNEL).setSmallIcon(R.drawable.ic_note).setContentTitle("Recording your ride")
                .setContentText("Tap to open").setContentIntent(open).setOngoing(true).build();
        try {
            if (Build.VERSION.SDK_INT >= 29) startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION);
            else startForeground(1, n);
        } catch (RuntimeException e) {
            Log.w(TAG, "Could not start recording", e);
            stopSelf();
            return START_NOT_STICKY;
        }
        if (locations == null && checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED) {
            locations = getSystemService(LocationManager.class);
            locations.requestLocationUpdates(LocationManager.GPS_PROVIDER, 1000L, 0f, this, Looper.getMainLooper());
            wake = getSystemService(PowerManager.class).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "biketrips:ride");
            wake.acquire(24 * 60 * 60 * 1000L);
        }
        return START_NOT_STICKY;
    }

    @Override public void onLocationChanged(Location l) {
        StringBuilder b = new StringBuilder(String.format(Locale.US, "{\"la\":%.6f,\"lo\":%.6f,\"t\":%d,\"acc\":%.1f",
                l.getLatitude(), l.getLongitude(), l.getTime(), l.hasAccuracy() ? l.getAccuracy() : 30f));
        if (l.hasAltitude()) b.append(String.format(Locale.US, ",\"e\":%.1f", l.getAltitude()));
        if (l.hasSpeed()) b.append(String.format(Locale.US, ",\"v\":%.2f", l.getSpeed()));
        b.append("}\n");
        synchronized (LOCK) {
            try (FileOutputStream o = new FileOutputStream(queue(this), true)) {
                o.write(b.toString().getBytes(StandardCharsets.UTF_8));
            } catch (IOException e) {
                Log.w(TAG, "Could not save point", e);
            }
        }
    }

    @Override public void onProviderEnabled(String p) { }
    @Override public void onProviderDisabled(String p) { }
    @Override @SuppressWarnings("deprecation") public void onStatusChanged(String p, int s, Bundle b) { }

    @Override public void onDestroy() {
        if (locations != null) locations.removeUpdates(this);
        if (wake != null && wake.isHeld()) wake.release();
        super.onDestroy();
    }

    @Override public IBinder onBind(Intent i) { return null; }
}

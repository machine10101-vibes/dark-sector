package online.darksector.ashenreach;

import android.app.Activity;
import android.app.PendingIntent;
import android.content.*;
import android.content.pm.*;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import android.widget.Toast;
import java.io.*;
import java.net.*;
import java.security.MessageDigest;
import java.util.*;
import java.util.concurrent.Executors;
import java.util.concurrent.ExecutorService;
import org.json.JSONObject;

/** Invoked from the native title screen via Godot's JavaClassWrapper. */
public final class Updates {
    private static final String ROOT = "https://machine10101-vibes.github.io/dark-sector/";
    private static final ExecutorService io = Executors.newSingleThreadExecutor();
    private static volatile String status = "Check for updates";
    private static volatile boolean busy, ready;
    private static int expectedCode;
    private static String expectedHash;
    private static long expectedSize;
    private static final String RETRY = "Retry update";
    private static final String INSTALL = "Install update";

    public static String label() { return status; }

    public static synchronized void check(Activity activity) {
        if (busy || ready) return;
        busy = true;
        status = "Checking updates";
        Context ctx = activity.getApplicationContext();
        io.execute(() -> {
            try {
                PackageInfo app = installed(ctx);
                File file = target(ctx);
                JSONObject manifest = manifest();
                if (!ctx.getPackageName().equals(manifest.getString("package")))
                    throw new IOException("Wrong channel");
                expectedCode = manifest.getInt("code");
                if (expectedCode <= app.versionCode) {
                    file.delete();
                    status = "Up to date  " + app.versionName;
                    return;
                }
                expectedSize = manifest.getLong("size");
                expectedHash = manifest.getString("sha256");
                int count = manifest.getInt("parts");
                if (expectedSize < 1 || expectedSize > 512L*1024*1024 || count < 1 ||
                    count > 256 || !expectedHash.matches("[0-9a-f]{64}"))
                    throw new IOException("Bad update metadata");
                if (!valid(ctx, file)) {
                    File partial = new File(ctx.getCacheDir(), "sector.part");
                    try {
                        try (FileOutputStream out = new FileOutputStream(partial)) {
                            long total = 0;
                            byte[] buffer = new byte[131072];
                            for (int i=0; i<count; ++i) {
                                String name = "android/" + expectedHash + "/" + i + ".bin";
                                try (InputStream in = open(name)) {
                                    int n;
                                    while ((n = in.read(buffer)) != -1) {
                                        total += n;
                                        if (total > expectedSize) throw new IOException("Too large");
                                        out.write(buffer, 0, n);
                                        status = "Updating  " + (100L*total/expectedSize) + "%";
                                    }
                                }
                            }
                            out.getFD().sync();
                        }
                        status = "Verifying update";
                        if (partial.length() != expectedSize || !expectedHash.equals(hash(partial)))
                            throw new IOException("Incomplete download");
                        if (!partial.renameTo(file)) throw new IOException("Cannot stage update");
                    } finally {
                        partial.delete();
                    }
                    if (!valid(ctx, file)) {
                        file.delete();
                        throw new IOException("Update identity mismatch");
                    }
                }
                ready = true;
                status = INSTALL;
            } catch (Exception error) {
                status = RETRY;
            } finally {
                busy = false;
            }
        });
    }

    private static File target(Context ctx) {
        return new File(ctx.getCacheDir(), "Dark-Sector.apk");
    }

    private static InputStream open(String name) throws IOException {
        HttpURLConnection http = (HttpURLConnection) new URL(ROOT + name).openConnection();
        http.setInstanceFollowRedirects(false);
        http.setUseCaches(false);
        http.setConnectTimeout(12000);
        http.setReadTimeout(30000);
        if (http.getResponseCode() != 200) {
            http.disconnect();
            throw new IOException("Update server unavailable");
        }
        return http.getInputStream();
    }

    private static JSONObject manifest() throws Exception {
        try (InputStream in = open("android.json?t=" + System.currentTimeMillis())) {
            ByteArrayOutputStream data = new ByteArrayOutputStream();
            byte[] buf = new byte[1024];
            int n;
            while ((n = in.read(buf)) != -1) {
                if (data.size()+n > 8192) throw new IOException("Oversized manifest");
                data.write(buf, 0, n);
            }
            return new JSONObject(data.toString("UTF-8"));
        }
    }

    private static String hash(File file) throws Exception {
        MessageDigest md = MessageDigest.getInstance("SHA-256");
        try (InputStream in = new FileInputStream(file)) {
            byte[] b = new byte[131072];
            int n;
            while ((n = in.read(b)) != -1) md.update(b, 0, n);
        }
        StringBuilder hex = new StringBuilder();
        for (byte b : md.digest()) hex.append(String.format(Locale.ROOT,"%02x", b & 255));
        return hex.toString();
    }

    private static PackageInfo installed(Context ctx) throws Exception {
        return ctx.getPackageManager().getPackageInfo(ctx.getPackageName(), PackageManager.GET_SIGNATURES);
    }

    private static boolean valid(Context ctx, File file) throws Exception {
        if (!file.isFile() || file.length() != expectedSize || !expectedHash.equals(hash(file)))
            return false;
        PackageInfo next = ctx.getPackageManager().getPackageArchiveInfo(
            file.getAbsolutePath(), PackageManager.GET_SIGNATURES);
        PackageInfo app = installed(ctx);
        return next != null && app.packageName.equals(next.packageName)
            && next.versionCode == expectedCode && expectedCode > app.versionCode
            && app.signatures != null && app.signatures.length == 1
            && Arrays.equals(app.signatures, next.signatures);
    }

    // Only start an install from the title, never in the middle of a flight.
    public static synchronized void tap(Activity a) {
        if (busy) return;
        if (!ready) { check(a); return; }
        if (Build.VERSION.SDK_INT >= 26 && !a.getPackageManager().canRequestPackageInstalls()) {
            a.runOnUiThread(() -> {
                try {
                    Toast.makeText(a, "Allow updates from Dark Sector, then tap Install update again.", Toast.LENGTH_LONG).show();
                    a.startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:" + a.getPackageName())));
                } catch (RuntimeException error) { status = "Check install settings"; }
            });
            return;
        }
        busy = true;
        status = "Preparing install";
        io.execute(() -> {
            try {
                File file = target(a);
                if (!valid(a, file)) {
                    ready = false;
                    throw new IOException("Staged package expired");
                }
                install(a, file);
            } catch (Exception error) {
                status = ready ? INSTALL : RETRY;
                busy = false;
            }
        });
    }

    private static void install(Activity a, File file) throws Exception {
        Context ctx = a.getApplicationContext();
        PackageInstaller manager = ctx.getPackageManager().getPackageInstaller();
        PackageInstaller.SessionParams params = new PackageInstaller.SessionParams(
            PackageInstaller.SessionParams.MODE_FULL_INSTALL);
        params.setAppPackageName(ctx.getPackageName());
        params.setSize(file.length());
        if (Build.VERSION.SDK_INT >= 31)
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_REQUIRED);
        int id = manager.createSession(params);
        String action = ctx.getPackageName() + ".INSTALL." + UUID.randomUUID();
        BroadcastReceiver receiver = new BroadcastReceiver() {
            @Override public void onReceive(Context app, Intent result) {
                if (!action.equals(result.getAction())) return;
                int code = result.getIntExtra(PackageInstaller.EXTRA_STATUS, -1);
                if (code == PackageInstaller.STATUS_PENDING_USER_ACTION) {
                    Intent request = result.getParcelableExtra(Intent.EXTRA_INTENT);
                    if (request != null && !a.isDestroyed() && !a.isFinishing()) {
                        try {
                            a.startActivity(request);
                            return;
                        } catch (RuntimeException ignored) { }
                    }
                    manager.abandonSession(id);
                }
                app.unregisterReceiver(this);
                status = INSTALL;
                busy = false;
            }
        };
        boolean registered = false;
        try (PackageInstaller.Session session = manager.openSession(id)) {
            try (InputStream in = new FileInputStream(file);
                 OutputStream out = session.openWrite("base.apk", 0, file.length())) {
                byte[] b = new byte[131072];
                int n;
                while ((n = in.read(b)) != -1) out.write(b, 0, n);
                session.fsync(out);
            }
            IntentFilter filter = new IntentFilter(action);
            if (Build.VERSION.SDK_INT >= 33) ctx.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED);
            else ctx.registerReceiver(receiver, filter);
            registered = true;
            int flags = Build.VERSION.SDK_INT >= 31 ? PendingIntent.FLAG_MUTABLE : 0;
            PendingIntent result = PendingIntent.getBroadcast(ctx, id,
                new Intent(action).setPackage(ctx.getPackageName()), flags);
            session.commit(result.getIntentSender());
        } catch (Exception error) {
            if (registered) ctx.unregisterReceiver(receiver);
            manager.abandonSession(id);
            throw error;
        }
    }
}
